class_name MatchScene
extends Node3D
## Puts a playable match on screen: the simulation, the arena, a rig per
## fighter, the right camera, effects and HUD. It is also where a seat's
## `controller` becomes a real InputSource, because local sources need the
## camera and bots live outside the core.

signal finished

var config: MatchConfig
var world: SimWorld
var arena: Arena
var brawl: BrawlMatch
var camera: Camera3D
var hud: Hud
var vfx: VfxDirector
var _locals: Array[LocalInputSource] = []


## Returns the problems that stopped the match, or an empty list.
func start(match_config: MatchConfig, tier: GraphicsTier = null, with_hud: bool = true) -> PackedStringArray:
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
				c.input_source = SparringBot.new(config.seed_value * 31 + i * 7919 + 1)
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
		Mannequin.new().bind(f)

	# One local player gets the third-person camera. Otherwise everyone
	# shares one view of the whole floor.
	if human_seats.size() == 1:
		var follow := FollowCamera.new()
		var local: LocalInputSource = _locals[0]
		follow.pad = local.pad if local.device == LocalInputSource.Device.GAMEPAD else -1
		add_child(follow)
		follow.follow(world.fighters[human_seats[0]], world)
		local.aim_mode = LocalInputSource.AimMode.CAMERA
		camera = follow
		if local.device == LocalInputSource.Device.KEYBOARD_MOUSE and DisplayServer.get_name() != "headless":
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	else:
		var overview := OverviewCamera.new()
		overview.world = world
		add_child(overview)
		camera = overview
		for l: LocalInputSource in _locals:
			l.aim_mode = LocalInputSource.AimMode.POINTER
	camera.current = true
	for l: LocalInputSource in _locals:
		l.camera = camera

	vfx = VfxDirector.new()
	add_child(vfx)
	vfx.attach(world, camera)
	if with_hud:
		hud = Hud.new()
		add_child(hud)
		hud.attach(brawl, "Esc: back to the menu")
	brawl.match_ended.connect(func(_team: int) -> void: finished.emit())
	return problems


func _exit_tree() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
