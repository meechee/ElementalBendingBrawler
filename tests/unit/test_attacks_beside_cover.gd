extends TestCase
## Cover is for fighting from. An attack thrown from beside a boulder, a
## pillar, a low wall or the cistern wall must do exactly what it does in the
## open: cover only stops what is aimed through it. Found on real hardware:
## the Tidewright's wide wave died on the boulder its caster stood next to.

const BUTTONS: Dictionary[StringName, int] = {
	&"light": InputRecord.LIGHT,
	&"heavy": InputRecord.HEAVY,
	&"ranged": InputRecord.RANGED,
	&"signature": InputRecord.SIGNATURE,
}
const DISTANCES: Array[float] = [1.5, 2.5, 4.0, 5.8]
## Where the caster stands in the bare 18 m test arena.
const CASTER := Vector2(0, 4)
const GAP: float = 0.02


## Damage a target `metres` ahead takes from one use of `slot`. `place` puts
## cover into the world before the fight; `at` and `facing` move the caster.
func _dealt(id: StringName, slot: StringName, metres: float, place: Callable = Callable(),
		at: Vector2 = CASTER, facing: Vector2 = Vector2(0, -1)) -> float:
	var w: SimWorld = make_world()
	if place.is_valid():
		place.call(w.collision, at, facing)
	return _dealt_in(w, id, slot, metres, at, facing)


## The same in a world that is already built. Frees the world.
func _dealt_in(w: SimWorld, id: StringName, slot: StringName, metres: float, at: Vector2,
		facing: Vector2) -> float:
	var a: Fighter = add_fighter(w, id, at, -1, facing)
	var b: Fighter = add_fighter(w, &"water", at + facing * metres, -1, -facing)
	a.focus = Fighter.MAX_FOCUS
	script_of(a).held.aim = facing
	script_of(a).tap(BUTTONS[slot])
	if id == &"earth" and slot == Sim.SLOT_RANGED:
		# Two presses: raise the rock, then send it.
		step(w, 45)
		script_of(a).tap(BUTTONS[slot])
	step(w, 150)
	var dealt: float = 0.0
	# Being thrown against the stone afterwards is not the attack itself, and
	# neither is lying in the fire it left.
	for e: CombatEvent in events_of(w, CombatEvent.Type.HIT):
		if e.move_id != &"slam":
			dealt += e.amount
	w.free()
	return dealt


## A world holding the real arena's cover, with nothing drawn.
func _quarrelstone() -> SimWorld:
	var w: SimWorld = make_world()
	var arena := Quarrelstone.new()
	w.add_child(arena)
	arena.build(w, false)
	return w


## Cover standing to one side of the caster, touching them.
func _beside(radius: float, height: float, side: float, ahead: float = 0.0) -> Callable:
	return func(c: CollisionWorld, at: Vector2, facing: Vector2) -> void:
		var right: Vector2 = facing.orthogonal() * side
		c.add_circle(at + right * (radius + Fighter.RADIUS + GAP) + facing * ahead, radius, height)


func _wall_beside(side: float) -> Callable:
	return func(c: CollisionWorld, at: Vector2, facing: Vector2) -> void:
		var right: Vector2 = facing.orthogonal() * side
		# A low wall running alongside the line of fire.
		c.add_box(at + right * (Quarrelstone.WALL_HALF.y + Fighter.RADIUS + GAP),
			Quarrelstone.WALL_HALF, atan2(facing.x, facing.y) + PI * 0.5, Quarrelstone.WALL_HEIGHT)


func _behind(radius: float, height: float) -> Callable:
	return func(c: CollisionWorld, at: Vector2, facing: Vector2) -> void:
		c.add_circle(at - facing * (radius + Fighter.RADIUS + GAP), radius, height)


func _same_as_open(label: String, place: Callable, at: Vector2 = CASTER,
		facing: Vector2 = Vector2(0, -1)) -> void:
	for id: StringName in ElementRegistry.ids():
		for slot: StringName in BUTTONS:
			var best: float = 0.0
			for metres: float in DISTANCES:
				var open: float = _dealt(id, slot, metres)
				var covered: float = _dealt(id, slot, metres, place, at, facing)
				best = maxf(best, open)
				eq(covered, open, "%s %s at %s m, %s" % [id, slot, metres, label])
			check(best > 0.0, "%s %s lands somewhere in the open" % [id, slot])


func test_beside_a_boulder() -> void:
	for side: float in [-1.0, 1.0]:
		_same_as_open("boulder on the %s" % ("right" if side > 0.0 else "left"),
			_beside(Quarrelstone.BOULDER_RADIUS, Quarrelstone.BOULDER_HEIGHT, side))


func test_leaning_out_from_behind_a_boulder() -> void:
	# The boulder is half a metre ahead and to one side: the classic peek.
	for side: float in [-1.0, 1.0]:
		_same_as_open("peeking past a boulder on the %s" % ("right" if side > 0.0 else "left"),
			_beside(Quarrelstone.BOULDER_RADIUS, Quarrelstone.BOULDER_HEIGHT, side, 0.5))


func test_beside_a_pillar() -> void:
	for side: float in [-1.0, 1.0]:
		_same_as_open("pillar on the %s" % ("right" if side > 0.0 else "left"),
			_beside(Quarrelstone.PILLAR_RADIUS, Quarrelstone.PILLAR_HEIGHT, side))


func test_alongside_a_low_wall() -> void:
	for side: float in [-1.0, 1.0]:
		_same_as_open("low wall on the %s" % ("right" if side > 0.0 else "left"), _wall_beside(side))


func test_back_against_cover() -> void:
	_same_as_open("back against a boulder", _behind(Quarrelstone.BOULDER_RADIUS, Quarrelstone.BOULDER_HEIGHT))
	_same_as_open("back against a pillar", _behind(Quarrelstone.PILLAR_RADIUS, Quarrelstone.PILLAR_HEIGHT))


func test_against_the_cistern_wall() -> void:
	var edge: float = 18.0 - Fighter.RADIUS
	_same_as_open("back to the cistern wall", Callable(), Vector2(0, edge), Vector2(0, -1))
	_same_as_open("along the cistern wall", Callable(), Vector2(edge, 3.0), Vector2(0, -1))


func test_cover_in_the_way_still_stops_everything() -> void:
	# The other half of the rule: nothing passes through cover it is aimed at.
	var in_front: Callable = func(c: CollisionWorld, at: Vector2, facing: Vector2) -> void:
		c.add_circle(at + facing * 1.7, Quarrelstone.PILLAR_RADIUS, Quarrelstone.PILLAR_HEIGHT)
	for id: StringName in ElementRegistry.ids():
		for slot: StringName in [Sim.SLOT_LIGHT, Sim.SLOT_HEAVY, Sim.SLOT_RANGED]:
			eq(_dealt(id, slot, 4.0, in_front), 0.0, "%s %s through a pillar" % [id, slot])


func test_a_wide_shot_cannot_be_slid_through_cover_it_touches() -> void:
	# Standing against a pillar and aiming into it is still aiming into it.
	var hugged: Callable = func(c: CollisionWorld, at: Vector2, facing: Vector2) -> void:
		c.add_circle(at + facing * (Quarrelstone.PILLAR_RADIUS + Fighter.RADIUS + GAP),
			Quarrelstone.PILLAR_RADIUS, Quarrelstone.PILLAR_HEIGHT)
	for id: StringName in ElementRegistry.ids():
		for slot: StringName in [Sim.SLOT_LIGHT, Sim.SLOT_HEAVY, Sim.SLOT_RANGED]:
			eq(_dealt(id, slot, 4.0, hugged), 0.0, "%s %s with the nose against a pillar" % [id, slot])


func test_the_spot_found_on_real_hardware() -> void:
	# (-2.5, 5.5) on the Quarrelstone is 0.65 m from a boulder: nearer than
	# the wave is wide. It did nothing from there at any distance.
	var heavy: MoveData = ElementRegistry.get_element(&"water").moves[Sim.SLOT_HEAVY]
	for metres: float in [1.5, 3.0, 4.5, 5.8]:
		eq(_dealt_in(_quarrelstone(), &"water", Sim.SLOT_HEAVY, metres, Vector2(-2.5, 5.5), Vector2(0, -1)),
			heavy.damage, "Sluice Gate from beside the boulder at %s m" % metres)


func test_every_attack_from_against_every_kind_of_arena_cover() -> void:
	# Stand touching each kind of cover on the real arena, at several points
	# round it, and attack along it both ways. Wherever the lane to the target
	# is otherwise clear, the result must match the open floor.
	var probe: SimWorld = _quarrelstone()
	var kinds: Dictionary[String, CollisionWorld.Obstacle] = {}
	for c: Cover in probe.covers():
		var label: String = "%s %.1f m out" % [Cover.Kind.keys()[c.kind], c.obstacle.center.length()]
		if not kinds.has(label):
			kinds[label] = c.obstacle
	eq(kinds.size(), 3, "low wall, pillar and boulder (%s)" % ", ".join(kinds.keys()))
	var stances: Array[Array] = []  # [label, at, facing]
	for label: String in kinds:
		var o: CollisionWorld.Obstacle = kinds[label]
		for i: int in 6:
			var out: Vector2
			var at: Vector2
			if o.shape == CollisionWorld.Shape.CIRCLE:
				out = Vector2.from_angle(TAU * i / 6.0 + 0.3)
				at = o.center + out * (o.radius + Fighter.RADIUS + GAP)
			else:
				out = Vector2(0, 1 if i % 2 == 0 else -1).rotated(o.rotation)
				var along: Vector2 = Vector2(1, 0).rotated(o.rotation) * (float(i / 2) - 1.0) * 1.2
				at = o.center + along + out * (o.half_extents.y + Fighter.RADIUS + GAP)
			for turn: float in [-1.0, 1.0]:
				stances.append([label, at, out.orthogonal() * turn])
	var open: Dictionary[String, float] = {}
	var tried: int = 0
	for id: StringName in ElementRegistry.ids():
		for slot: StringName in BUTTONS:
			var metres: float = 4.0 if slot == Sim.SLOT_RANGED else minf(ElementRegistry.get_element(id).moves[slot].reach, 4.0) * 0.8
			open["%s %s" % [id, slot]] = _dealt(id, slot, metres)
			for s: Array in stances:
				# Next to a loose boulder the Stonewright's special sends that
				# boulder instead of raising a rock: its own rule, tested with
				# the earth moves.
				if id == &"earth" and slot == Sim.SLOT_RANGED and String(s[0]).begins_with("BOULDER"):
					continue
				var at: Vector2 = s[1]
				var facing: Vector2 = s[2]
				var to: Vector2 = at + facing * (metres + 1.5)
				if to.length() > probe.collision.arena_radius - 1.5:
					continue
				var lane_clear: bool = true
				for found: Array in probe.collision.sweep_all(at, to, 1.4):
					if (found[1] as CollisionWorld.Obstacle) != kinds[s[0]]:
						lane_clear = false
				if not lane_clear:
					continue
				tried += 1
				eq(_dealt_in(_quarrelstone(), id, slot, metres, at, facing), open["%s %s" % [id, slot]],
					"%s %s at %s m from against the %s at %s facing %s" % [id, slot, metres, s[0], at, facing])
	probe.free()
	check(tried >= 300, "only %d stances had a clear lane" % tried)
	for key: String in open:
		check(open[key] > 0.0, "%s lands in the open at its test distance" % key)
