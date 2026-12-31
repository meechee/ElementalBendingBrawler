class_name MoveFx
extends RefCounted
## Turns the events written into a fighter's clips into drawn effects, so an
## effect starts on the drawing where the body causes it: the heel comes
## down and the floor cracks on the same drawing.
##
## Event fields: kind, and usually either `bone` (start at that point on the
## body, dropped to the floor for ground effects) or `ahead` (metres in front
## of the fighter, on the floor). `size` scales it.


static func spawn(rig: FighterRig, e: Dictionary) -> void:
	var root: Node3D = _root(rig)
	if root == null:
		return
	var def: ElementDef = rig.fighter.element
	var size: float = float(e.get("size", 1.0))
	var facing: float = atan2(-rig.fighter.facing.x, -rig.fighter.facing.y)
	match e["kind"]:
		&"dust":
			var dusty: Vector3 = _floor_point(rig, e)
			_add(root, FloorFx.puff(rig.fighter.world, dusty, size, _seed(rig)), dusty)
		&"crack":
			var crack: FxCrack = FxCrack.make(size, _seed(rig), def)
			_add(root, crack, _floor_point(rig, e))
			_add(root, FloorFx.puff(rig.fighter.world, _floor_point(rig, e), size * 0.8, _seed(rig) + 3), _floor_point(rig, e))
			_shake(rig, 0.05 * size)
		&"cobble_pop":
			var side: float = float(e.get("side", 0.0))
			var pop: FxCobblePop = FxCobblePop.make(def, _seed(rig) + (13 if side > 0.0 else 0))
			pop.slot = rig.fighter.slot
			pop.side = side
			pop.size = FxCobbleTrail.COBBLE * size
			var out_of: Vector3 = rig.floor_ahead(FxCobbleTrail.LEAD, side * FxCobbleTrail.SIDE)
			_add(root, pop, out_of, facing)
			_add(root, FxCrack.make(0.42, pop.seed_value, def), out_of, facing)
		&"palm_burst":
			var at: Vector3 = rig.point(e.get("bone", &"hand_r"))
			_add(root, FxPalmBurst.make(def, _seed(rig)), at, facing)
			_shake(rig, 0.08)
		&"swell":
			var swell := FxSwell.new()
			swell.rig = rig
			_add(root, swell, Vector3.ZERO)
		&"puff":
			var puff: FxDust = FxDust.make(size, _seed(rig))
			if e.get("blown", false):
				puff = FxDust.blown(Vector3(rig.fighter.facing.x, 0.0, rig.fighter.facing.y), size, _seed(rig))
			puff.airborne = true
			_add(root, puff, rig.point(e.get("bone", &"hand_r")))
		&"sand":
			var hand: Vector3 = rig.point(e.get("bone", &"hand_r"))
			_add(root, FxSand.make(size, _seed(rig), hand.y - rig.fighter.pos.y), hand)
		&"stone_set":
			var stone: FxSetStone = FxSetStone.make(def, _seed(rig), e["block"])
			_add(root, stone, rig.floor_ahead(float(e.get("ahead", 0.0)), float(e.get("side", 0.0))), facing)
			rig.add_prop(stone)
		&"stone_carried":
			var load_: FxSetStone = FxSetStone.make(def, _seed(rig), e["block"])
			load_.carry(rig, int(e["until"]), rig.floor_ahead(float(e.get("ahead", 0.0)), float(e.get("side", 0.0))))
			_add(root, load_, Vector3.ZERO, facing)
			rig.add_prop(load_)
		&"element_on":
			# An entrance or a win: the element on the hands, or on a foot.
			var trail: FxSceneTrail = FxSceneTrail.on(rig, e)
			_add(root, trail, Vector3.ZERO)
			rig.add_prop(trail)
		&"element_round":
			var coil: FxCoil = FxCoil.round_of(rig.fighter, 0.42 * size, float(e.get("turns", 1.6)), float(e.get("high", 1.42)))
			coil.until = Stepped.tick() + int(e["for"])
			_add(root, coil, Vector3.ZERO)
			rig.add_prop(coil)
		&"splash":
			_add(root, FxSpill.make(size, _seed(rig)), _floor_point(rig, e))
		&"spark_flash":
			var ahead := Vector3(rig.fighter.facing.x, 0.05, rig.fighter.facing.y)
			_add(root, FxFlame.burst(ahead, 3, 0.55 * size, 34.0, _seed(rig)), rig.point(e.get("bone", &"hand_r")))
		&"flame_jet" when rig.fighter.current_slot == Sim.SLOT_SIGNATURE:
			# The first of the two kicks. The blows that hurt draw their own.
			var up := Vector3(rig.fighter.facing.x, 0.35, rig.fighter.facing.y)
			_add(root, FxFlame.make(PackedVector3Array([up * 1.7]), 0.6, _seed(rig), 0.5), rig.point(e.get("bone", &"foot_l")))
		&"thud":
			var flat: Vector3 = _floor_point(rig, {"bone": &"hips"})
			_add(root, FloorFx.puff(rig.fighter.world, flat, 1.3 * size, _seed(rig)), flat)
			_shake(rig, 0.12)


## A heavy foot coming down at a run knocks a little dust out of the paving, or
## a little spray out of a puddle.
static func footfall(rig: FighterRig, at: Vector3, weight: float) -> void:
	var root: Node3D = _root(rig)
	if root != null:
		_add(root, FloorFx.puff(rig.fighter.world, at, 0.30 * weight, _seed(rig) + int(at.x * 31.0)), Vector3(at.x, 0.0, at.z))


## A cue from the simulation that belongs to this rig's fighter.
static func on_cue(rig: FighterRig, cue_name: StringName, at: Vector3, info: Dictionary) -> void:
	var root: Node3D = _root(rig)
	if root == null:
		return
	match cue_name:
		&"quarry_ring":
			var ring := FxQuarryRing.new()
			ring.element = rig.fighter.element
			ring.data = info["data"]
			ring.radius = float(info["radius"])
			ring.height = float(info["height"])
			ring.spots = info["spots"]
			ring.seed_value = _seed(rig) + int(info["ring"])
			_add(root, ring, Vector3(at.x, 0.0, at.z))
			_shake(rig, 0.2 + 0.08 * int(info["ring"]))


## A blow this rig's fighter landed. A thrown stone breaks on whoever it hit.
static func on_hit(rig: FighterRig, e: CombatEvent) -> void:
	var root: Node3D = _root(rig)
	var def: ElementDef = rig.fighter.element
	if root == null or def == null or def.id != &"earth":
		return
	var from: Vector3 = rig.fighter.global_position if rig.fighter.is_inside_tree() else rig.fighter.pos
	var way := Vector3(e.position.x - from.x, 0.0, e.position.z - from.z)
	for slot: StringName in [Sim.SLOT_LIGHT, Sim.SLOT_RANGED]:
		var move: MoveData = def.moves.get(slot)
		if move != null and move.id == e.move_id:
			var size: float = FxCobbleTrail.COBBLE if slot == Sim.SLOT_LIGHT else move.radius
			# On the body, with the stone's own size in front of it.
			var at: Vector3 = VfxDirector.landed_at(e, rig.fighter.world.fighter_in_slot(e.target), rig.fighter)
			var broken: FxShatter = FxShatter.make(def, _seed(rig), size, way)
			broken.waits = true
			_add(root, broken, at - way.normalized() * size * 0.5)


## The drawn body of a fighter, or null while they are a mannequin.
static func rig_of(f: Fighter) -> FighterRig:
	for child: Node in f.get_children():
		if child is FighterRig:
			return child as FighterRig
	return null


## Where they stand in the frame that is being shown.
static func seen_at(who: Fighter) -> Vector3:
	var rig: FighterRig = rig_of(who)
	if rig == null or rig.motion == null:
		return who.pos
	return rig.motion.root_was.origin.lerp(rig.motion.root.origin, Stepped.part())


## Where effects that outlive their maker go, for a node that is not a rig: a
## thrown stone leaves its dust behind.
static func root_near(node: Node) -> Node3D:
	while node != null:
		if node is SimWorld:
			var root: Variant = node.get_meta(&"fx_root") if node.has_meta(&"fx_root") else null
			return root as Node3D if is_instance_valid(root) else node as Node3D
		node = node.get_parent()
	return null


static func _root(rig: FighterRig) -> Node3D:
	var root: Node3D = rig.fx_root
	if root == null or not is_instance_valid(root):
		return null
	if rig.fighter != null and rig.fighter.world != null:
		rig.fighter.world.set_meta(&"fx_root", root)
	return root


## An effect that lasts as long as a state does (a guard). Returns null when
## the trade has none. The rig calls leave() on it when the state ends.
static func state_fx(rig: FighterRig, state: StringName) -> Node3D:
	if state != &"guard" or rig.fighter.element == null:
		return null
	match rig.fighter.element.id:
		&"earth":
			var wall := FxTerrace.new()
			wall.element = rig.fighter.element
			rig.fighter.add_child(wall)
			return wall
		&"water":
			var ring := FxWaterGuard.new()
			rig.fighter.add_child(ring)
			return ring
		&"fire":
			var flames := FxFireGuard.new()
			rig.fighter.add_child(flames)
			return flames
		&"air":
			var vane := FxWindGuard.new()
			rig.fighter.add_child(vane)
			return vane
	return null


static func _floor_point(rig: FighterRig, e: Dictionary) -> Vector3:
	if e.has("ahead"):
		return rig.floor_ahead(float(e["ahead"]), float(e.get("side", 0.0)))
	var p: Vector3 = rig.point(e.get("bone", &"hips"))
	return Vector3(p.x, 0.0, p.z)


## Leave an effect on the floor under a thing that may be gone before it is: the
## hole stays when the stone that came out of it has been sent off.
static func leave(fx: Node3D, under: Node3D) -> void:
	var root: Node3D = root_near(under)
	if root == null or not under.is_inside_tree():
		under.add_child(fx)
	else:
		_add(root, fx, under.global_position * Vector3(1.0, 0.0, 1.0), under.global_rotation.y)


static func _add(root: Node3D, fx: Node3D, at: Vector3, yaw: float = 0.0) -> void:
	fx.position = at
	fx.rotation.y = yaw
	root.add_child(fx)


static func _seed(rig: FighterRig) -> int:
	# Changes from use to use but is the same every time a moment is replayed.
	var tick: int = rig.fighter.world.tick if rig.fighter.world != null else 0
	return tick * 31 + rig.fighter.slot * 7


static func _shake(rig: FighterRig, amount: float) -> void:
	var cam: Camera3D = rig.get_viewport().get_camera_3d() if rig.is_inside_tree() else null
	if cam != null and cam.has_method(&"add_shake"):
		cam.call(&"add_shake", amount)
