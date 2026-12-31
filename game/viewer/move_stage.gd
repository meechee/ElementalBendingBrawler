class_name MoveStage
extends Node3D
## The move viewer's world: the real simulation in the real arena, with one
## fighter and a sparring partner, on a clock that is turned by hand. Play, slow down, step either way, loop. Tools and tests
## drive this class; MoveViewer puts buttons and a camera on it.
##
## Nothing here is a second copy of the rules. A take presses buttons, the
## simulation answers, and stepping back is done by playing the take again
## from its start up to the tick before.

signal take_selected(take: MoveTake)
signal moved(tick: int)

## Where the two meet, and the way the fighter faces: in the open middle, on
## the pale half of the disc, with a pillar and a boulder behind them.
const SPOT := Vector2(0.0, -2.0)
const AXIS := Vector2(1.0, 0.0)
const SPEEDS: Array[float] = [1.0, 0.5, 0.25, 0.1]
## Quiet ticks kept after the last thing in a take has finished.
const TAIL: int = 40
const TAIL_AFTER_KNOCKOUT: int = 80
const LONGEST: int = 900

var world: SimWorld
var yard: Arena
var fighter: Fighter
var partner: Fighter
var vfx: VfxDirector
var sound: ArenaSound
## Effects set off by the bodies live here, so a restart can clear them.
var fx: Node3D
var takes: Array[MoveTake] = []
var take: MoveTake
## Ticks into the take.
var tick: int = 0
var playing: bool = true
var speed: float = 1.0
var loop: bool = true
## The way the fighter on show faces. Set before build() to switch sides.
var axis: Vector2 = AXIS
## Which seat of the trade each is dressed as (see SeatLooks). Set before
## build(). A partner in no seat, -1, wears plain training kit; seat 1 makes
## the pair the two fighters of a mirror match.
var seat: int = 0
var partner_seat: int = -1

var _hands: Array[ScriptedInputSource] = []
var _rigs: Array[FighterRig] = []
var _acc: float = 0.0
var _with_visuals: bool = true


## Build the yard and put `trade` on it. Returns the takes it can play.
func build(trade: StringName, with_visuals: bool = true) -> Array[MoveTake]:
	_with_visuals = with_visuals
	world = SimWorld.new()
	world.name = "World"
	add_child(world)
	yard = Quarrelstone.new()
	add_child(yard)
	yard.build(world, with_visuals)
	if with_visuals:
		GraphicsSettings.apply_to_sun(yard.get_node_or_null(^"Sun") as DirectionalLight3D, 60.0)
	fx = Node3D.new()
	fx.name = "BodyEffects"
	add_child(fx)
	world.set_meta(&"fx_root", fx)
	# The partner is the same trade when that trade has its real body, and a
	# Stonewright otherwise, so reactions are always shown on a finished rig.
	var partner_trade: StringName = trade if RigFactory.ready(trade) else &"earth"
	fighter = _add(trade, SeatLooks.look(trade, seat), SeatLooks.kit(trade, seat), "Fighter")
	if partner_seat < 0:
		partner = _add(partner_trade, _partner_look(partner_trade), _partner_tints(partner_trade), "Partner")
	else:
		partner = _add(partner_trade, SeatLooks.look(partner_trade, partner_seat), SeatLooks.kit(partner_trade, partner_seat), "Partner")
	if with_visuals:
		vfx = VfxDirector.new()
		add_child(vfx)
		vfx.attach(world, null)
		sound = ArenaSound.new()
		add_child(sound)
		sound.listen(world, fighter)
	takes = MoveTake.all_for(fighter.element, partner.element)
	select(takes[0])
	return takes


func _add(trade: StringName, look: LookRecord, tints: Dictionary, label: String) -> Fighter:
	var f := Fighter.new()
	f.slot = world.fighters.size()
	f.team = f.slot
	f.display_name = label
	f.look = look
	var hand := ScriptedInputSource.new()
	f.input_source = hand
	_hands.append(hand)
	f.set_element(ElementRegistry.get_element(trade))
	world.add_fighter(f)
	f.reset_for_round(SPOT, axis)
	if _with_visuals:
		var visual: FighterVisual = RigFactory.for_fighter(f)
		if visual is FighterRig:
			(visual as FighterRig).tints = tints
		visual.bind(f)
		if visual is FighterRig:
			(visual as FighterRig).fx_root = fx
			_rigs.append(visual as FighterRig)
	return f


## The sparring partner is the same trade in plain training kit: grey hair,
## and the outfit with most of its colour washed out, so the two are never
## mistaken and the trade's colour belongs to the fighter on show.
static func _partner_look(trade: StringName) -> LookRecord:
	var look: LookRecord = RigPalette.default_look(trade)
	look.set_part(&"skin", look.get_part(&"skin") + 1)
	look.set_part(&"hair_colour", 10)
	look.set_part(&"height", 0)
	return look


static func _partner_tints(trade: StringName) -> Dictionary:
	var out: Dictionary = {}
	var outfit: Dictionary = RigPalette.OUTFITS.get(trade, {})
	for mat: StringName in outfit:
		var c: Color = outfit[mat]
		var grey: float = c.get_luminance()
		out[mat] = c.lerp(Color(grey, grey * 0.97, grey * 0.92), 0.72).lerp(Color("b9ad9a"), 0.18)
	return out


## The camera effects should shake and face.
func set_camera(camera: Camera3D) -> void:
	if vfx != null:
		vfx.camera = camera
	if camera is OrbitCamera:
		(camera as OrbitCamera).see_through_on(self)


func take_named(id: StringName) -> MoveTake:
	for t: MoveTake in takes:
		if t.id == id:
			return t
	return null


func select(next: MoveTake) -> void:
	if next == null:
		return
	take = next
	if take.scene != &"" and take.length <= 0 and not _rigs.is_empty():
		take.length = _rigs[0].scene_length(take.scene) + TAIL
	if take.beats.is_empty():
		_hush(true)
		var found: int = _measure(take.length)
		_hush(false)
		if take.length <= 0:
			take.length = found
		take.beats.resize(take.length + 1)
	restart()
	take_selected.emit(take)


## Back to the first tick of the take, with the floor clear.
func restart() -> void:
	# Everything a take leaves behind goes: thrown and raised things, and
	# every drawn effect.
	world.reset_round()
	for holder: Node in [vfx, fx]:
		if holder != null:
			for n: Node in holder.get_children():
				n.free()
	var front: Vector2 = -axis if take.turned else axis
	fighter.reset_for_round(SPOT - axis * (take.gap * 0.5 + take.lead), front)
	partner.reset_for_round(SPOT + axis * take.gap * 0.5, -axis)
	fighter.health = take.health
	fighter.focus = take.focus
	partner.focus = take.partner_focus
	for i: int in _hands.size():
		_hands[i].reset()
		_hands[i].held = InputRecord.new()
		_hands[i].held.aim = front if i == 0 else -axis
	for rig: FighterRig in _rigs:
		rig.reset()
	tick = 0
	_acc = 0.0
	Stepped.tick_override = 0
	for i: int in _rigs.size():
		var scene: StringName = take.scene if i == 0 else take.partner_scene
		if scene != &"":
			_rigs[i].perform(scene)
	moved.emit(tick)


## Play `count` ticks. At the end of the take this starts it again, or stops
## if looping is off.
func advance(count: int = 1) -> void:
	for i: int in count:
		if tick >= take.length:
			if not loop:
				playing = false
				break
			restart()
		_one_tick()
	moved.emit(tick)


## Go straight to a tick of the take, forwards or backwards.
func seek(to: int) -> void:
	to = clampi(to, 0, take.length)
	_hush(true)
	if to < tick:
		restart()
	while tick < to:
		_one_tick()
	_settle()
	_hush(false)
	moved.emit(tick)


## Ticks nobody watches go by without a sound.
func _hush(on: bool) -> void:
	if sound != null:
		sound.deaf = on


## Stop, and move by `count` ticks (negative steps back).
func step(count: int) -> void:
	playing = false
	seek(tick + count)


## The beat the fighter's move is in right now: 0 gather, 1 strike,
## 2 settle, -1 when no move is running.
func beat() -> int:
	if fighter.status == Fighter.Status.MOVE and fighter.current != null:
		return fighter.current.phase()
	return -1


func _physics_process(_delta: float) -> void:
	if not playing or take == null:
		return
	if sound != null:
		sound.pace = speed
	_acc += speed
	var due: int = int(_acc)
	if due > 0:
		_acc -= due
		advance(due)


## Between two ticks the bodies are shown part of the way, so slow motion is
## smooth. Stopped, they are shown on the tick itself.
func _process(_delta: float) -> void:
	show_part(clampf(_acc + speed * Engine.get_physics_interpolation_fraction(), 0.0, 1.0) if playing else 1.0)


## Show everything this far, 0 to 1, from the last tick to this one. The engine
## knows nothing of slowed down ticks, so what has been thrown is put in its
## place by hand.
func show_part(part: float) -> void:
	Stepped.part_override = part
	for e: SimEntity in world.entities:
		var shot := e as Projectile
		if shot != null:
			shot.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
			shot.position = shot.pos - Vector3(shot.dir.x, 0.0, shot.dir.y) * shot.speed * Sim.DT * (1.0 - part)


func _one_tick() -> void:
	_press(tick)
	tick += 1
	Stepped.tick_override = tick
	world.step()
	for rig: FighterRig in _rigs:
		rig.advance()


func _press(at: int) -> void:
	for hand: ScriptedInputSource in _hands:
		hand.held.buttons = 0
		hand.held.move = Vector2.ZERO
	for p: Dictionary in take.presses:
		var hand: ScriptedInputSource = _hands[int(p["who"])]
		var start: int = int(p["at"])
		if p.has("tap"):
			if at == start:
				hand.tap(int(p["tap"]))
		elif p.has("falling"):
			var falls: Fighter = fighter if int(p["who"]) == 0 else partner
			# Once, as they come past knee height.
			if at >= start and falls.fallen and falls.pos.y < 0.4 and falls.pos.y - falls.vel.y * Sim.DT >= 0.4:
				hand.tap(int(p["falling"]))
		elif at >= start and at < int(p["until"]):
			if p.has("hold"):
				hand.held.buttons |= int(p["hold"])
			else:
				# x of the stick is towards the other fighter.
				var stick: Vector2 = p["walk"]
				if p.has("round"):
					stick = stick.rotated(float(p["round"]) * TAU * (at - start) / float(int(p["until"]) - start))
				var forward: Vector2 = axis if int(p["who"]) == 0 else -axis
				hand.held.move = forward * stick.x + Vector2(-forward.y, forward.x) * stick.y


## Effects made while many ticks were played in one go have not had their
## own turn yet. Give them one, so each shows the drawing it should be on.
func _settle() -> void:
	for holder: Node in [vfx, fx, world]:
		if holder != null:
			_give_turn(holder)


## Not propagate_call(): that locks each node while it walks its children,
## and an effect that draws by adding a child in its turn would be refused.
static func _give_turn(node: Node) -> void:
	for child: Node in node.get_children():
		_give_turn(child)
	if node.has_method(&"_process") and not node.is_queued_for_deletion():
		node.call(&"_process", 0.0)


## Play the take through once, unseen, to find how long it is: until nobody
## is pressing, moving, stunned or in the air and nothing is flying, plus a
## short tail. A take with a set length is played for exactly that long. The
## beat of every tick and the ticks of every hit are noted on the way, for
## the timeline.
func _measure(set_length: int = 0) -> int:
	restart()
	var last: int = take.last_press()
	var quiet: int = 0
	var n: int = 0
	var marks := PackedInt32Array()
	var note: Callable = func(e: CombatEvent) -> void:
		if e.type in [CombatEvent.Type.HIT, CombatEvent.Type.GUARD, CombatEvent.Type.GUARD_BREAK, CombatEvent.Type.KNOCKOUT]:
			if marks.is_empty() or marks[-1] != world.tick:
				marks.append(world.tick)
	world.combat_event.connect(note)
	var start: int = world.tick
	take.beats = PackedInt32Array([beat()])
	while n < (set_length if set_length > 0 else LONGEST):
		_press(n)
		n += 1
		world.step()
		take.beats.append(beat())
		if set_length > 0:
			continue
		var busy: bool = n <= last
		for f: Fighter in [fighter, partner]:
			if f.status == Fighter.Status.MOVE or f.status == Fighter.Status.HITSTUN or f.pos.y > 0.01:
				busy = true
		for e: SimEntity in world.entities:
			if e is Projectile and e.alive:
				busy = true
		quiet = 0 if busy else quiet + 1
		var down: bool = fighter.is_knocked_out() or partner.is_knocked_out()
		if quiet >= (TAIL_AFTER_KNOCKOUT if down else TAIL):
			break
	world.combat_event.disconnect(note)
	take.marks = PackedInt32Array()
	for m: int in marks:
		take.marks.append(m - start)
	return n


func _exit_tree() -> void:
	Stepped.tick_override = -1
	Stepped.part_override = 1.0
