class_name VfxDirector
extends Node3D
## Listens to the simulation's events and cues and draws the reactions:
## impact stars, dust rings, camera shake. The simulation never waits on or
## knows about any of this, so it can be swapped or switched off freely.
## The effects lane owns this file from here on.

var world: SimWorld
var camera: Camera3D:
	set(value):
		camera = value
		if ground != null:
			ground.camera = value
## The marks on the floor and the state of the stones.
var ground: GroundView
## Broken stone left on the floor.
var rubble: RubbleField
## The whirl in progress, for the stones it picks up.
var _whirl: FxTowerWind


func attach(sim_world: SimWorld, view: Camera3D) -> void:
	world = sim_world
	camera = view
	world.combat_event.connect(_on_event)
	world.cue.connect(_on_cue)
	ground = GroundView.new()
	ground.attach(world, camera)
	add_child(ground)
	rubble = RubbleField.new()
	rubble.attach(world)
	add_child(rubble)


## Put one of every effect in the scene, out of sight under the floor, and
## return the node holding them. Drawing them for a few frames makes the
## renderer prepare their shaders before the fight, so the first real hit or
## thrown rock does not stall a frame. The caller frees the node.
func prewarm() -> Node3D:
	var stage := Node3D.new()
	stage.name = "Prewarm"
	stage.position = Vector3(0, -4.0, 0)
	add_child(stage)
	Facets.stock()
	var slot: int = 0
	for id: StringName in ElementRegistry.ids():
		var def: ElementDef = ElementRegistry.get_element(id)
		for move: MoveData in def.moves.values():
			if move.effect == null:
				continue
			var effect: Node3D = move.effect.new()
			if effect.has_method(&"setup"):
				effect.call(&"setup", def, move)
			effect.position = Vector3(slot % 6 - 2.5, 0, slot / 6 - 2.0) * 1.5
			stage.add_child(effect)
			slot += 1
		stage.add_child(ImpactBurst.make(Vector3(slot % 6, 0, 3), 0.5, def.accent, def.main))
	# Opaque and see-through flat colours are two different shaders.
	stage.add_child(DustRing.make(Vector3(0, 0, 4), 1.0, EarthFx.DUST))
	stage.add_child(DustRing.make(Vector3(2, 0, 4), 1.0, Color(0.9, 0.86, 0.76, 0.6)))
	for kind: Ground.Kind in [Ground.Kind.WET, Ground.Kind.FIRE, Ground.Kind.STEAM]:
		var mark := Ground.Mark.new()
		mark.kind = kind
		mark.ticks_left = 600
		var drawn: GroundView.MarkNode = GroundView.make(kind, kind + 1)
		drawn.position = Vector3(kind * 3.0 - 3.0, 0, 6)
		stage.add_child(drawn)
		drawn.show_mark(mark, Stepped.moment() / Sim.POSE_TICKS, false)
	var stock := Node3D.new()
	stock.name = "Stock"
	stage.add_child(stock)
	_prewarm_earth(stock)
	_prewarm_states(stock)
	var stone := MeshInstance3D.new()
	stone.mesh = Shapes.rock(0.5, 3)
	stone.position = Vector3(4, 0, 4)
	stone.material_override = Toon.material(Color.GRAY, Color.DIM_GRAY, 0.0)
	var paint := ShaderMaterial.new()
	paint.shader = GroundView.STONE_STATE
	stone.material_overlay = paint
	stage.add_child(stone)
	stage.add_child(FxStreaks.make(Vector3.FORWARD, 1.0, EarthFx.DUST_TONES, 1))
	var plain := PlainSwing.new()
	plain.setup(null, load("res://game/core/combat/moves/defaults/light.tres") as MoveData)
	stage.add_child(plain)
	return stage


## Every drawing the Stonewright has, in each of its variants, so that the
## first of its kind in a match costs no more than the tenth.
func _prewarm_earth(stage: Node3D) -> void:
	var earth: ElementDef = ElementRegistry.get_element(&"earth")
	for v: int in FxShapes.VARIANTS:
		for size: float in [0.6, 1.0, 1.5, 2.0]:
			stage.add_child(FxCrack.make(size, v, earth))
			stage.add_child(FxDust.make(size, v))
		for size: float in [0.3, 0.55]:
			stage.add_child(FxShatter.make(earth, v, size, Vector3.FORWARD))
	for v: int in Facets.VARIANTS:
		for tint: float in [0.0, 0.05]:
			for proportions: Vector2 in Facets.BLOCKS:
				stage.add_child(EarthFx.block(Vector3(1.0, proportions.x, proportions.y), v, tint))
	var wall := FxTerrace.new()
	wall.element = earth
	stage.add_child(wall)


## One of each kind of stone again, glassy, as when it stands in the camera's
## way, and with water, soot or cracks over it. To the renderer those are other
## drawings than the plain stone, and it has to get each of them ready.
func _prewarm_states(stage: Node3D) -> void:
	var over := ShaderMaterial.new()
	over.shader = GroundView.STONE_STATE
	var from: Array[Node] = stage.find_children("*", "MeshInstance3D", true, false)
	for child: Node in world.get_children():
		if child is Cover:
			from.append_array(child.find_children("*", "MeshInstance3D", true, false))
	var had: Dictionary[String, bool] = {}
	for node: Node in from:
		var one := node as MeshInstance3D
		var paint: Material = one.material_override if one.material_override != null else \
			(one.get_active_material(0) if one.mesh != null and one.mesh.get_surface_count() > 0 else null)
		if paint == null:
			continue
		var format: int = RenderingServer.mesh_get_surface(one.mesh.get_rid(), 0).get("format", 0)
		var kind: String = "%d %d" % [(paint as ShaderMaterial).shader.get_instance_id() if paint is ShaderMaterial else 0, format]
		# Glassy, painted over, and both.
		for state: int in 3:
			# Paint goes over any mesh alike, whatever it is painted with itself.
			var key: String = kind if state == 0 else "over %d %d" % [state, format]
			if had.has(key):
				continue
			had[key] = true
			var again := MeshInstance3D.new()
			again.mesh = one.mesh
			again.material_override = paint
			again.scale = Vector3.ONE * 0.2
			if state != 1:
				again.transparency = 0.5
			if state != 0:
				again.material_overlay = over
			stage.add_child(again)


func _on_event(e: CombatEvent) -> void:
	var def: ElementDef = ElementRegistry.get_element(e.element_id)
	var by: Fighter = world.fighter_in_slot(e.source)
	var hurt: Fighter = world.fighter_in_slot(e.target)
	var at: Vector3 = landed_at(e, hurt, by)
	var nearer: float = _nearer(at, hurt, by)
	var first: Color = def.accent if def != null else Color(1.0, 0.95, 0.8)
	var second: Color = def.main if def != null else Color(0.9, 0.8, 0.6)
	match e.type:
		CombatEvent.Type.MOVE_STARTED:
			var starter: Fighter = world.fighter_in_slot(e.source)
			if starter != null and e.element_id == &"air":
				_wind_round(starter)
			elif starter != null and e.element_id == &"water" and starter.current_slot in [Sim.SLOT_HEAVY, Sim.SLOT_RANGED]:
				var drawn_up: FxCoil = FxCoil.round_of(starter, 0.24, 1.25, 0.78)
				drawn_up.speed = 7.0
				add_child(drawn_up)
			if starter != null and starter.current_slot != Sim.SLOT_MOBILITY:
				var trail: FxHandTrail = FxHandTrail.behind(starter)
				if trail != null:
					add_child(trail)
		CombatEvent.Type.HIT:
			# Sized by the hit, but never so big that it hides the fight from
			# the third-person camera.
			# Fire's own burst is the mark of a blow of fire; the star is only its spark.
			_star(at, hit_size(e.amount) * (0.45 if e.element_id == &"fire" else 1.0), first, second, 7, nearer)
			_shake(0.05 + e.amount * 0.012)
			_felt(e, at, def)
			if e.amount >= BLAST_FROM:
				_light(at, second, e.amount / 35.0)
		CombatEvent.Type.GUARD:
			_star(at, 0.6, Color(0.9, 0.95, 1.0), Color(0.7, 0.8, 0.95), 4, nearer)
			_knock_camera(e, 0.05)
		CombatEvent.Type.PERFECT_GUARD:
			_star(at, 1.0, Color.WHITE, Color(0.75, 0.92, 1.0), 8, nearer)
			_shake(0.12)
			_knock_camera(e, 0.10)
		CombatEvent.Type.GUARD_BREAK:
			_star(at, 1.5, first, Color.WHITE, 9, nearer)
			_shake(0.3)
			_light(at, second, 0.4)
		CombatEvent.Type.KNOCKOUT:
			_star(e.position + Vector3(0, 1.2, 0), 0.6 if e.element_id == &"fire" else 1.7, first, second, 11)
			add_child(DustRing.make(e.position, 2.4, EarthFx.DUST))
			_shake(0.5)
			_light(e.position, second, 1.0)


## How far from the middle of the chest a blow is drawn: on the body, or on the
## arms that stopped it.
const SKIN: float = 0.22
const ARMS: float = 0.42
## Half a body from front to back, clothes and hair included, with a little over.
const BACK: float = 0.45


## Where a blow is drawn. The event of a thrown thing is where its round edge
## met the round edge of the fighter, up to a metre in front of them, and at
## arm's length that is in the thrower's own hands: the hit would seem to be on
## the wrong body. A close attack only says who was hit, not on which side.
static func landed_at(e: CombatEvent, hurt: Fighter, by: Fighter) -> Vector3:
	if hurt == null or e.move_id == &"slam":
		return e.position
	var off: Vector3 = e.position - hurt.chest()
	var side := Vector3(off.x, 0.0, off.z)
	if side.length() < 0.1 and by != null:
		side = (by.pos - hurt.pos) * Vector3(1.0, 0.0, 1.0)
	# Between where the rules have the chest and where a low stance has it: a
	# stone flies at the one height and has to break on the other.
	var rig: FighterRig = MoveFx.rig_of(hurt)
	var chest: Vector3 = hurt.chest()
	if rig != null and rig.is_inside_tree():
		var drawn: Vector3 = rig.point(&"chest")
		chest = Vector3(drawn.x, lerpf(drawn.y, chest.y, 0.6), drawn.z)
	return chest + side.normalized() * (SKIN if e.type == CombatEvent.Type.HIT else ARMS) + Vector3(0.0, clampf(off.y, -0.7, 0.5), 0.0)


## A landed blow shows and is felt in the direction it went: strokes out of
## the far side, dust off the heels when it throws somebody, and a knock of
## the camera for the two it happened to.
func _felt(e: CombatEvent, at: Vector3, def: ElementDef) -> void:
	var hurt: Fighter = world.fighter_in_slot(e.target)
	if hurt == null or hurt.blow_dir == Vector2.ZERO:
		return
	var way := Vector3(hurt.blow_dir.x, 0.12, hurt.blow_dir.y)
	var strength: float = clampf(e.amount / 22.0, 0.0, 1.0)
	# Paint flying at the camera would fill the picture, so there is less of
	# it the closer it would come.
	var size: float = lerpf(0.55, 1.35, strength) * _room_for(at, at + way * 2.4)
	if def != null and def.id == &"water" and size > 0.3:
		_mark(FxSplash.make(size * 0.85, world.tick * 13 + e.target, way, false), at - Vector3(0, 0.15, 0))
	elif def != null and def.id == &"fire" and e.amount >= 30.0:
		pass  # The signature is a wall of flame round them already.
	elif def != null and def.id == &"fire" and size > 0.3:
		_mark(FxFlame.burst(way, 3 + int(strength * 3.0), size * 0.95, 34.0, world.tick * 13 + e.target), at)
	elif def != null and def.id == &"air" and size > 0.3:
		_mark(FxWindBurst.make(way, 2 + int(strength * 3.0), size * 0.95, world.tick * 13 + e.target), at)
	elif size > 0.3:
		_mark(FxStreaks.make(way, size, paints_of(def), world.tick * 13 + e.target), at)
	if e.amount >= HEAVY_FROM:
		_mark(FloorFx.blown(world, hurt.pos, way, lerpf(0.6, 1.1, strength), world.tick * 7 + e.target), Vector3(hurt.pos.x, 0.0, hurt.pos.z))
	_knock_camera(e, lerpf(0.05, 0.30, strength))


## What a blow leaves, from the moment it is seen to land.
func _mark(fx: DrawnFx, at: Vector3) -> void:
	fx.waits = true
	add_at(fx, at)


## 0 to 1: how much may be drawn between two points without it getting in the
## camera's face.
func _room_for(from: Vector3, to: Vector3) -> float:
	if camera == null or not is_instance_valid(camera) or not camera.is_inside_tree():
		return 1.0
	var eye: Vector3 = camera.global_position
	return smoothstep(1.2, 4.0, Geometry3D.get_closest_point_to_segment(eye, from, to).distance_to(eye))


## Only the two in it feel a blow through the camera.
func _knock_camera(e: CombatEvent, metres: float) -> void:
	var view := camera as FollowCamera
	if view == null or not is_instance_valid(view) or view.target == null:
		return
	var hurt: Fighter = world.fighter_in_slot(e.target)
	if hurt == null or (view.target.slot != e.source and view.target.slot != e.target):
		return
	view.add_knock(Vector3(hurt.blow_dir.x, 0.0, hurt.blow_dir.y), metres)


## A trade's three paints: its body, its bright and its dark.
static func paints_of(def: ElementDef) -> Array[Color]:
	if def == null or def.id == &"earth":
		return EarthFx.DUST_TONES
	return [def.main.lerp(def.accent, 0.25), def.accent, def.shadow]


func add_at(fx: Node3D, at: Vector3) -> void:
	fx.position = at
	add_child(fx)


## From here on a blow knocks its target off their stance.
const HEAVY_FROM: float = 8.0
## Damage from which a blow lights up its surroundings.
const BLAST_FROM: float = 12.0


func _light(at: Vector3, colour: Color, size: float) -> void:
	var light: BlastLight = BlastLight.make(at, colour, size)
	if light != null:
		add_child(light)


func _on_cue(cue_name: StringName, at: Vector3, element_id: StringName, _data: Dictionary) -> void:
	var def: ElementDef = ElementRegistry.get_element(element_id)
	match cue_name:
		&"swing":
			_swing(at, def, _data)
		&"dash":
			var who: Fighter = world.fighter_in_slot(int(_data.get("slot", -1)))
			var going: Vector2 = _data.get("facing", Vector2.ZERO)
			if element_id == &"water" and who != null:
				add_at(FxSplash.make(0.8, world.tick, Vector3(-going.x, 0, -going.y)), Vector3(at.x, 0, at.z))
				add_child(FxGlide.behind(who))
				return
			if element_id == &"fire" and who != null:
				add_at(FloorFx.blown(world, at, Vector3(-going.x, 0, -going.y), 0.9, world.tick), Vector3(at.x, 0, at.z))
				add_child(FxFlue.behind(who))
				return
			if element_id == &"air" and who != null:
				add_at(FloorFx.blown(world, at, Vector3(-going.x, 0, -going.y), 0.6, world.tick), Vector3(at.x, 0, at.z))
				add_at(FxWindBurst.make(Vector3(-going.x, 0.1, -going.y), 2, 0.7, world.tick), at + Vector3(0, 0.8, 0))
				_wind_behind(who, 20)
				return
			# The dust goes back, the way a sprinter's does.
			add_at(FloorFx.blown(world, at, Vector3(-going.x, 0, -going.y), 0.9, world.tick) if going != Vector2.ZERO \
				else FloorFx.puff(world, at, 0.8, world.tick), Vector3(at.x, 0, at.z))
			if who != null:
				var rush: MoveData = def.moves.get(Sim.SLOT_MOBILITY)
				add_child(FxRush.behind_of(who, going, rush.reach if rush != null else 6.0))
		&"column_rises":
			var caller: Fighter = world.fighter_in_slot(int(_data.get("slot", -1)))
			if caller != null and caller.current != null:
				add_child(FxHighWater.over(caller))
		&"column_lands":
			var lane := Vector3(_data["facing"].x, 0, _data["facing"].y)
			for i: int in 3:
				var off: Vector3 = lane.cross(Vector3.UP) * float(_data["data"].params["width"]) * [0.0, 0.42, -0.42][i]
				add_at(FxSplash.make([2.0, 1.5, 1.5][i], world.tick + i * 7, lane * 0.6), Vector3(at.x, 0, at.z) + lane * float(_data["length"]) * [1.0, 0.86, 0.82][i] + off)
			_shake(0.45)
			_light(at + lane * float(_data["length"]) * 0.7, WaterFx.MAIN, 0.8)
		&"cone":
			var burner: Fighter = world.fighter_in_slot(int(_data.get("slot", -1)))
			if burner != null and burner.current != null:
				add_child(FxFiringDay.over(burner))
			_shake(0.5)
			_light(at + Vector3(_data["facing"].x, 0.4, _data["facing"].y) * 4.0, FireFx.MAIN, 1.0)
		&"breath_in":
			var drawn: Fighter = world.fighter_in_slot(int(_data.get("slot", -1)))
			if drawn != null:
				add_child(FxBreath.of(drawn))
		&"flying_kick":
			var kicker: Fighter = world.fighter_in_slot(int(_data.get("slot", -1)))
			var ahead := Vector3(_data["facing"].x, 0.0, _data["facing"].y)
			if kicker != null:
				var spear: FxFlame = FxFlame.make(PackedVector3Array([ahead * 2.3, ahead.rotated(Vector3.UP, 0.34) * 1.5, ahead.rotated(Vector3.UP, -0.34) * 1.5]), 0.55, world.tick, 0.2)
				spear.rig = MoveFx.rig_of(kicker)
				spear.bone = &"foot_l"
				add_at(spear, kicker.chest() + ahead * 0.6)
		&"backdraft":
			var fan := PackedVector3Array()
			for i: int in 5:
				fan.append(Vector3(_data["facing"].x, 0.0, _data["facing"].y).rotated(Vector3.UP, deg_to_rad(-44.0 + 22.0 * i)) * (2.1 if i % 2 == 0 else 1.7))
			add_at(FxFlame.make(fan, 0.62, world.tick, 0.35), at + Vector3(0, 1.0, 0))
			_shake(0.15)
			_light(at, FireFx.MAIN, 0.4)
		&"updraft":
			add_child(FloorFx.ring(world, at, 1.5))
			add_at(FloorFx.puff(world, at, 0.9, world.tick), at)
			var up: MoveData = _data["data"]
			add_at(FxUpdraft.make(up.reach, world.tick), at)
		&"slips_behind":
			var slipper: Fighter = world.fighter_in_slot(int(_data.get("slot", -1)))
			if slipper != null:
				add_at(FxWindBurst.make(Vector3(_data["facing"].x, 0.1, _data["facing"].y), 3, 0.9, world.tick), at + Vector3(0, 1.0, 0))
				_wind_behind(slipper, 20, 14)
		&"tower_rises":
			var caller: Fighter = world.fighter_in_slot(int(_data.get("slot", -1)))
			if caller != null and caller.current != null:
				_whirl = FxTowerWind.over(caller)
				add_child(_whirl)
			add_child(DustRing.make(at, 3.0, EarthFx.DUST))
			_shake(0.3)
		&"stone_whirled":
			if is_instance_valid(_whirl):
				_whirl.carry(at)
		&"tower_throws":
			if is_instance_valid(_whirl):
				_whirl.let_go()
			add_child(DustRing.make(at, 6.5, EarthFx.DUST))
			_shake(0.45)
		&"dart_bursts":
			add_at(FxFlame.burst(Vector3(_data["facing"].x, 0.0, _data["facing"].y), 6, 0.8, 90.0, world.tick), at)
			_star(at, 0.6, FireFx.CORE, FireFx.MAIN, 6)
		&"turned", &"led_past":
			if element_id == &"water":
				var guard: Fighter = world.fighter_in_slot(int(_data.get("slot", -1)))
				var round_: FxCurrent = FxCurrent.make(float(_data.get("side", 1.0)))
				if guard != null:
					round_.rotation.y = atan2(-guard.facing.x, -guard.facing.y)
					add_at(round_, guard.pos)
			elif element_id == &"air":
				add_at(FxWindBurst.make(Vector3(_data["facing"].x, 0.05, _data["facing"].y), 3, 0.9, world.tick), at)
		&"skip":
			add_at(FxSplash.make(0.55, world.tick, Vector3.UP, false), at)
		&"skid":
			var on: Vector2 = _data.get("facing", Vector2.ZERO)
			add_at(FloorFx.blown(world, at, Vector3(on.x, 0, on.y), 0.75, world.tick + 5), Vector3(at.x, 0, at.z))
		&"land":
			var fell: float = float(_data.get("speed", 0.0))
			add_child(FloorFx.ring(world, at, clampf(0.5 + fell * 0.09, 0.6, 1.7)))
			if fell > 6.0:
				_shake(0.03 * fell - 0.1)
		&"tech":
			add_child(FloorFx.ring(world, at, 1.2))
		&"near_miss":
			var thrower: Fighter = world.fighter_in_slot(int(_data.get("source", -1)))
			var towards: Vector3 = thrower.pos - at if thrower != null else Vector3.FORWARD
			add_at(FxMiss.make(towards, [Color("fbf4e4"), Color.WHITE, Color("cdbd9c")] as Array[Color], world.tick), at)
		&"shrugged":
			# It landed on somebody planted like stone: chips, and no give.
			add_at(FxShatter.make(def, world.tick, 0.16, Vector3.UP), at)
		&"no_focus", &"no_breath":
			# The button was pressed and the move could not start: the element
			# fizzles out in front of them, so the press never looks ignored. No
			# star, which is what a hit looks like.
			var asked: Fighter = world.fighter_in_slot(int(_data.get("slot", -1)))
			var out: Vector3 = Vector3(asked.facing.x, 0.0, asked.facing.y) * 0.5 if asked != null else Vector3.ZERO
			add_at(fizzle(element_id, world.tick), at + out)
		&"stomp":
			add_child(FloorFx.ring(world, at, 1.6))
			_shake(0.12)
		&"slam":
			# Thrown into something hard: dust all round and a jolt.
			add_child(DustRing.make(at * Vector3(1, 0, 1), 1.8, EarthFx.DUST))
			_star(at, 1.0, Color(0.97, 0.94, 0.86), Color(0.8, 0.74, 0.62), 9)
			_shake(0.3)
		&"quarry_ring":
			_light(at, def.main if def != null else Color.WHITE, 0.8)
		&"rock_raised":
			add_child(DustRing.make(at, 1.0, EarthFx.DUST))
		&"launch":
			# A thrown stone leaves a kick of dust where it left the floor. The
			# small ones of a light attack are off the floor already.
			if element_id == &"earth":
				var thrower: Fighter = world.fighter_in_slot(int(_data.get("slot", -1)))
				if thrower == null or thrower.current_slot != Sim.SLOT_LIGHT:
					add_child(DustRing.make(at, 0.7, EarthFx.DUST))
			elif element_id == &"air":
				_let_off(world.fighter_in_slot(int(_data.get("slot", -1))))
		&"impact_cover" when element_id == &"water":
			_mark(FxSplash.make(0.9, world.tick, Vector3.UP, false), at)
		&"impact_cover":
			_star(at, 0.55, Color(0.95, 0.92, 0.85),
				def.main if def != null else Color.GRAY, 5)
		&"cover_cracked":
			add_child(DustRing.make(at, 1.4, EarthFx.DUST))
		&"cover_sent":
			# A stone driven off whole leaves only the dust where it stood.
			add_child(DustRing.make(at, 1.3, EarthFx.DUST))
		&"cover_rubble":
			add_child(DustRing.make(at, 2.0, EarthFx.DUST))
			_star(at + Vector3(0, 0.8, 0), 1.3, Color(0.95, 0.9, 0.8), Color(0.7, 0.65, 0.58), 6)
			_shake(0.18)
		&"splash":
			add_at(FxSplash.make(1.25, world.tick), at * Vector3(1, 0, 1))
		&"steam":
			add_child(DustRing.make(at, Ground.RULES.steam_radius, GroundView.SteamNode.LIGHT))
		&"steam_cleared":
			add_child(DustRing.make(at, Ground.RULES.steam_radius * 1.15, ElementRegistry.get_element(&"air").accent))
		&"fire_fed":
			add_child(DustRing.make(at, Ground.RULES.fed_radius * 1.1, ElementRegistry.get_element(&"air").main))
		&"stone_muddied":
			add_child(DustRing.make(at, 1.1, Color("8a7a63")))
		&"stone_burst":
			var fire: ElementDef = ElementRegistry.get_element(&"fire")
			_star(at + Vector3(0, 0.8, 0), 1.5, fire.accent, fire.main, 9)
			add_child(DustRing.make(at, Ground.RULES.burst_radius, fire.main))
			_shake(0.3)
		&"burned":
			_star(at + Vector3(0, 0.25, 0), 0.32, def.accent, def.main, 5)


## What is left of a move there was nothing for: drops, a wisp of smoke, a
## breath of wind, a little dust.
static func fizzle(element_id: StringName, seed_number: int) -> Node3D:
	if element_id == &"water":
		return FxSplash.make(0.34, seed_number, Vector3.UP, false)
	var tones: Array[Color] = EarthFx.DUST_TONES
	if element_id == &"fire":
		tones = [Color("6f645f"), Color("978a83"), Color("4a403d")]
	elif element_id == &"air":
		tones = WindFx.WISPS
	var puff: FxDust = FxDust.make(0.30, seed_number, tones)
	puff.airborne = true
	return puff


## The air a palm pushes out ahead of what it throws.
func _let_off(who: Fighter) -> void:
	if who == null or who.current_slot not in [Sim.SLOT_LIGHT, Sim.SLOT_RANGED]:
		return
	var ahead := Vector3(who.facing.x, 0.05, who.facing.y)
	var rig: FighterRig = MoveFx.rig_of(who)
	var bone: StringName = &"hand_l" if who.current_slot == Sim.SLOT_LIGHT and who.string_step % 2 == 1 else &"hand_r"
	add_at(FxWindBurst.make(ahead, 2, 0.75, world.tick), rig.point(bone) if rig != null else who.chest() + ahead * 0.6)


## The wind a Galewright gathers round themselves for a blow: a loop for a
## palm, wound right round them for anything bigger.
func _wind_round(who: Fighter) -> void:
	var coil: FxCoil
	match who.current_slot:
		Sim.SLOT_LIGHT:
			coil = FxCoil.round_of(who, 0.30, 0.8, 1.2)
			coil.way = 1.0 if who.string_step % 2 == 0 else -1.0
		Sim.SLOT_SIGNATURE:
			coil = FxCoil.round_of(who, 0.60, 2.1, 1.75)
		Sim.SLOT_HEAVY, Sim.SLOT_RANGED:
			coil = FxCoil.round_of(who, 0.46)
		Sim.SLOT_MOBILITY:
			coil = FxCoil.round_of(who, 0.40, 1.3, 1.3)
			coil.stays = true
			coil.speed = 15.0
		_:
			return
	add_child(coil)


## Lines of wind behind a Galewright who is going somewhere: off the head, a
## shoulder and the heels, for as long as the dodge lasts or for `ticks`.
func _wind_behind(who: Fighter, long: int, ticks: int = -1) -> void:
	var trail: FxWindTrail = FxWindTrail.behind(who, PackedVector3Array([Vector3(-0.50, 1.30, 0.0), Vector3(0.46, 0.95, 0.12),
		Vector3(-0.20, 0.35, 0.20)]), 0.30, long, world.tick)
	trail.spins = 0.40
	trail.lasts = ticks
	if ticks < 0:
		trail.dodge_of = who
	add_child(trail)


## Reach of a hit star at size 1, in metres, on its biggest drawing.
const STAR_REACH: float = 0.9
## The most of the picture's height a star's reach may take. A burst right in
## front of the third-person camera would otherwise fill the screen.
const MAX_ON_SCREEN: float = 0.2


## The largest size a star `distance` metres from a camera with this vertical
## field of view (in degrees) may be drawn at.
static func screen_cap(distance: float, fov_degrees: float) -> float:
	return maxf(0.05, distance * tan(deg_to_rad(fov_degrees) * 0.5) * 2.0 * MAX_ON_SCREEN / STAR_REACH)


## An impact star, held small enough for the camera in use.
func _star(at: Vector3, size: float, first: Color, second: Color, points: int = 7, nearer: float = ImpactBurst.NEARER) -> void:
	var view: Camera3D = camera if is_instance_valid(camera) else null
	if view != null and view.is_inside_tree():
		size = minf(size, screen_cap(view.global_position.distance_to(at), view.fov))
	add_child(ImpactBurst.make(at, size, first, second, points, nearer))


## How far towards the camera a burst has to be drawn (metres) to show on the
## one who was hit, also when their back is to us, and to stay behind the one
## who struck: in front of their back it would look like a hit on them.
func _nearer(at: Vector3, hurt: Fighter, by: Fighter) -> float:
	var view: Camera3D = camera if is_instance_valid(camera) else null
	var out: float = ImpactBurst.NEARER
	if view == null or not view.is_inside_tree():
		return out
	var away: Vector3 = -view.global_basis.z
	if hurt != null:
		out = maxf(out, (at - hurt.chest()).dot(away) + BACK)
	var past: float = (at - by.chest()).dot(away) if by != null and by != hurt else 0.0
	return clampf(past - BACK, 0.0, out) if past > 0.0 else out


## How big the star on a hit is drawn. A light hit gets a small one, so the
## element that landed is what shows and not the star; a signature fills out.
static func hit_size(damage: float) -> float:
	return clampf(0.2 + damage * 0.036, 0.3, 1.25)


## The drawn effect of a close attack: the move's own effect script if it has
## one, or a plain crescent so that no strike is ever invisible.
func _swing(at: Vector3, def: ElementDef, info: Dictionary) -> void:
	var move: MoveData = info.get("data") as MoveData
	var facing: Vector2 = info.get("facing", Vector2(0, -1))
	if move == null:
		return
	var effect: Node3D
	if move.effect != null and def != null:
		effect = move.effect.new()
		if effect.has_method(&"setup"):
			effect.call(&"setup", def, move)
	else:
		var plain := PlainSwing.new()
		plain.setup(def, move)
		effect = plain
	if effect is SwingEffect:
		(effect as SwingEffect).fighter = world.fighter_in_slot(int(info.get("slot", -1)))
	effect.position = at
	effect.rotation.y = atan2(-facing.x, -facing.y)
	add_child(effect)


func _shake(amount: float) -> void:
	if camera != null and is_instance_valid(camera) and camera.has_method(&"add_shake"):
		camera.call(&"add_shake", amount)


## Fallback for a strike with no effect of its own.
class PlainSwing extends SwingEffect:
	var _arc: MeshInstance3D

	func _build() -> void:
		drawings = 2
		var colour: Color = element.accent if element != null else Color(1.0, 0.97, 0.9)
		var radius: float = maxf(0.6, data.reach * 0.75)
		if data.arc_degrees >= 359.0:
			_arc = flat_part(Shapes.ring(radius * 0.9, radius, 32), colour, Vector3(0, Fighter.CHEST, 0))
		else:
			_arc = flat_part(Shapes.crescent(radius, 0.22, minf(data.arc_degrees, 170.0)), colour,
				Vector3(0, Fighter.CHEST, 0))
			_arc.rotation = Vector3(0.35, PI, 0)

	func _show(age: float) -> void:
		_arc.scale = Vector3.ONE * (1.0 + age * 0.15)
