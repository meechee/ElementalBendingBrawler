class_name MatchScene
extends Node3D
## Puts a playable match on screen: the simulation, the arena, a rig per
## fighter, the right camera, effects and HUD. It is also where a seat's
## `controller` becomes a real InputSource, because local sources need the
## camera and bots live outside the core.

signal finished

## Set before start() to follow a fighter that a bot plays, from behind.
var follow_seat: int = -1
## The stages around a duel, or null in any other match.
var director: DuelDirector

var config: MatchConfig
var world: SimWorld
var arena: Arena
var brawl: BrawlMatch
var camera: Camera3D
var hud: Hud
var vfx: VfxDirector
var sound: ArenaSound
var _locals: Array[LocalInputSource] = []
## How long the card that says who meets whom stands at the least, in seconds.
## Any button takes it away sooner, once everything is ready behind it.
var card_seconds: float = 2.4
## The loading curtain: the versus card on a layer of its own. Set it before
## start() when it is up already.
var curtain: CanvasLayer
var _card: VersusCard
## Frames still to draw behind it, and shapes still to cut.
var _curtain_frames: int = 0
var _to_cut: Array[Callable] = []
var _prewarm_stage: Node3D


const FOLLOW_SHADOW_REACH: float = 48.0
## Frames drawn behind the loading curtain before the match is shown.
const CURTAIN_FRAMES: int = 8
## Milliseconds of each frame that go into cutting shapes meanwhile. The card
## keeps moving.
const CUT_MS: float = 7.0


## Returns the problems that stopped the match, or an empty list. With
## `curtain`, the first frames are drawn behind the versus card while every
## effect and the announcer's lettering are shown once out of sight, so the
## renderer's first-use work is over before anyone sees the fight.
func start(match_config: MatchConfig, tier: GraphicsTier = null, with_hud: bool = true,
		curtain: bool = true) -> PackedStringArray:
	config = match_config
	var problems: PackedStringArray = config.validate()
	if not problems.is_empty():
		return problems
	GraphicsSettings.apply(tier if tier != null else GraphicsSettings.load_choice(), get_viewport())

	world = SimWorld.new()
	world.name = "World"
	add_child(world)
	arena = Quarrelstone.new()
	add_child(arena)
	arena.build(world, true)
	GraphicsSettings.apply_to_sun(arena.get_node_or_null(^"Sun") as DirectionalLight3D)

	var human_seats: Array[int] = []
	for i: int in config.combatants.size():
		var c: CombatantConfig = config.combatants[i]
		if c.input_source != null:
			continue
		match c.controller:
			&"keyboard":
				c.input_source = LocalInputSource.new(LocalInputSource.Device.KEYBOARD_MOUSE)
			&"gamepad":
				c.input_source = LocalInputSource.new(LocalInputSource.Device.GAMEPAD, c.device)
			&"bot":
				# 0 is the simple sparring bot, 1 to 3 the duellist at easy,
				# normal and hard.
				var bot_seed: int = config.seed_value * 31 + i * 7919 + 1
				c.input_source = SparringBot.new(bot_seed) if c.device <= 0 \
					else DuelistBot.new(bot_seed, clampi(c.device - 1, 0, 2) as DuelistBot.Level)
		if c.input_source is LocalInputSource:
			_locals.append(c.input_source as LocalInputSource)
			human_seats.append(i)

	brawl = BrawlMatch.new()
	brawl.name = "Match"
	add_child(brawl)
	problems = brawl.setup(config, world, arena)
	if not problems.is_empty():
		return problems
	for f: Fighter in world.fighters:
		RigFactory.for_fighter(f).bind(f)

	# One local player gets the third-person camera. Otherwise everyone
	# shares one view of the whole floor.
	var seat: int = human_seats[0] if human_seats.size() == 1 else follow_seat
	if human_seats.size() > 1:
		seat = -1
	if seat >= 0:
		var follow := FollowCamera.new()
		var local: LocalInputSource = _locals[0] if not _locals.is_empty() else null
		follow.pad = local.pad if local != null and local.device == LocalInputSource.Device.GAMEPAD else -1
		follow.lock = local == null
		add_child(follow)
		follow.follow(world.fighters[seat], world)
		# Each round starts looking at the middle from behind the fighter.
		brawl.round_started.connect(func(_number: int) -> void: follow.new_round())
		camera = follow
		if local != null:
			local.aim_mode = LocalInputSource.AimMode.CAMERA
		if local != null and local.device == LocalInputSource.Device.KEYBOARD_MOUSE and DisplayServer.get_name() != "headless":
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	else:
		var overview := OverviewCamera.new()
		overview.world = world
		add_child(overview)
		camera = overview
		for l: LocalInputSource in _locals:
			l.aim_mode = LocalInputSource.AimMode.POINTER
	camera.current = true
	# The third-person camera never sees lit ground further off than the far
	# side of the cistern, so its shadows can be spent on a shorter range.
	GraphicsSettings.apply_to_sun(arena.get_node_or_null(^"Sun") as DirectionalLight3D,
		FOLLOW_SHADOW_REACH if camera is FollowCamera else 0.0)
	for i: int in _locals.size():
		_locals[i].camera = camera
		if _locals[i].device == LocalInputSource.Device.GAMEPAD:
			add_child(PadFeel.for_player(world.fighters[human_seats[i]], _locals[i].pad))

	vfx = VfxDirector.new()
	add_child(vfx)
	vfx.attach(world, camera)
	sound = ArenaSound.new()
	add_child(sound)
	sound.attach(brawl, world.fighters[human_seats[0]] if human_seats.size() == 1 else null)
	var is_duel: bool = config.combatants.size() == 2 and camera is FollowCamera
	if is_duel:
		director = DuelDirector.new()
		add_child(director)
		director.attach(brawl, camera as FollowCamera, world.fighters[seat])
	if with_hud:
		if is_duel:
			var duel := DuelHud.new()
			duel.for_player(world.fighters[seat])
			duel.director = director
			hud = duel
		else:
			hud = Hud.new()
		add_child(hud)
		hud.attach(brawl, "Esc: pause")
		if human_seats.size() == 1:
			# One player at this machine: their own buttons stay on screen.
			hud.show_controls(world.fighters[human_seats[0]],
				_locals[0].device == LocalInputSource.Device.GAMEPAD)
			if hud is DuelHud:
				(hud as DuelHud).show_aim(_locals[0], camera)
	brawl.match_ended.connect(func(_team: int) -> void: finished.emit())
	if curtain and DisplayServer.get_name() != "headless":
		raise_curtain()
	return problems


## True while the loading curtain is still up or on its way out.
func is_loading() -> bool:
	return _card != null


func raise_curtain() -> void:
	if _card != null:
		return
	if curtain == null:
		curtain = VersusCard.sheet(config)
		add_child(curtain)
	_card = curtain.get_child(0)
	# Nobody comes on before the card is out of the way.
	brawl.auto_step = false
	_curtain_frames = CURTAIN_FRAMES
	_to_cut = BrushStock.jobs()
	_prewarm_stage = vfx.prewarm()
	if hud != null:
		hud.prewarm_lettering(CURTAIN_FRAMES - 2)


func _process(_delta: float) -> void:
	if _card == null:
		return
	var from: int = Time.get_ticks_usec()
	while not _to_cut.is_empty() and Time.get_ticks_usec() - from < CUT_MS * 1000.0:
		(_to_cut.pop_back() as Callable).call()
	if _curtain_frames > 0:
		_curtain_frames -= 1
		return
	if _prewarm_stage != null:
		_prewarm_stage.queue_free()
		_prewarm_stage = null
	if _to_cut.is_empty() and _card.age >= card_seconds and not _card.is_parting():
		_card.part()
		brawl.auto_step = true
		sound.over_all(&"cloth")
	if _card.has_gone():
		curtain.queue_free()
		curtain = null
		_card = null


## Ready or not, a button says "go on".
func _input(event: InputEvent) -> void:
	if _card != null and not _card.is_parting() and event.is_pressed() and not event.is_echo() \
			and (event is InputEventKey or event is InputEventMouseButton or event is InputEventJoypadButton):
		card_seconds = 0.0


func _exit_tree() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
