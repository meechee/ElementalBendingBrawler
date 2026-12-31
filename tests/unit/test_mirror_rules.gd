extends TestCase
## The rules that make Stonewright against Stonewright a contest: perfect
## guards, stone that a sent rock always breaks, rocks either fighter can
## send, a dash that goes through stone, and getting up after a launch.


func _pair(gap: float = 2.2) -> Array:
	var w: SimWorld = make_world()
	var a: Fighter = add_fighter(w, &"earth", Vector2.ZERO)
	var b: Fighter = add_fighter(w, &"earth", Vector2(0, -gap), -1, Vector2(0, 1))
	script_of(a).held.aim = Vector2(0, -1)
	script_of(b).held.aim = Vector2(0, 1)
	return [w, a, b]


func _blow(from: Fighter, damage: float = 10.0) -> HitInfo:
	var h := HitInfo.new()
	h.damage = damage
	h.knockback = 5.0
	h.direction = from.facing
	h.source = from.slot
	h.position = Vector3(0, 1, -1)
	return h


func test_a_guard_raised_just_in_time_costs_nothing_and_shoves_the_wall() -> void:
	var s: Array = _pair()
	var w: SimWorld = s[0]
	var a: Fighter = s[1]
	var b: Fighter = s[2]
	step(w, Fighter.PERFECT_REST)
	script_of(b).held.buttons = InputRecord.GUARD
	step(w, Fighter.PERFECT_TICKS - 1)
	var breath: float = b.breath
	eq(b.receive_hit(_blow(a)), HitInfo.Result.PERFECT, "met by a perfect guard")
	eq(b.health, Fighter.MAX_HEALTH, "no damage")
	eq(b.breath, breath, "no breath")
	eq(events_of(w, CombatEvent.Type.PERFECT_GUARD).size(), 1, "announced")
	script_of(b).held.buttons = 0
	step(w, 25)
	var wall: MoveData = b.element.moves[Sim.SLOT_GUARD]
	near(a.health, Fighter.MAX_HEALTH - wall.damage, 0.001, "the wall hits the attacker")
	check(a.pos.z > 0.8, "and pushes them back, to %.2f" % a.pos.z)


func test_a_guard_held_early_or_mashed_is_an_ordinary_guard() -> void:
	var s: Array = _pair()
	var w: SimWorld = s[0]
	var a: Fighter = s[1]
	var b: Fighter = s[2]
	step(w, Fighter.PERFECT_REST)
	script_of(b).held.buttons = InputRecord.GUARD
	step(w, Fighter.PERFECT_TICKS + 1)
	eq(b.receive_hit(_blow(a)), HitInfo.Result.GUARDED, "held too early")
	step(w, 20)
	# Let go for a moment and press again: no second chance at a perfect one.
	script_of(b).held.buttons = 0
	step(w, 5)
	script_of(b).held.buttons = InputRecord.GUARD
	step(w, 2)
	check(b.guarding, "guard is up")
	eq(b.receive_hit(_blow(a)), HitInfo.Result.GUARDED, "mashing earns nothing")


func test_heavy_breaks_even_a_perfect_guard() -> void:
	var s: Array = _pair()
	step(s[0], Fighter.PERFECT_REST)
	script_of(s[2]).held.buttons = InputRecord.GUARD
	step(s[0], 2)
	var h: HitInfo = _blow(s[1])
	h.breaks_guard = true
	eq((s[2] as Fighter).receive_hit(h), HitInfo.Result.GUARD_BROKEN, "broken")


func test_a_perfect_guard_from_behind_is_nothing() -> void:
	var s: Array = _pair()
	step(s[0], Fighter.PERFECT_REST)
	script_of(s[2]).held.buttons = InputRecord.GUARD
	step(s[0], 2)
	var h: HitInfo = _blow(s[1])
	h.direction = (s[2] as Fighter).facing
	eq((s[2] as Fighter).receive_hit(h), HitInfo.Result.HIT, "hit in the back")


func _raised(w: SimWorld) -> Array[Cover]:
	var out: Array[Cover] = []
	for c: Cover in w.covers():
		if c.kind == Cover.Kind.RAISED and c.is_solid():
			out.append(c)
	return out


func test_heave_leaves_a_wide_thin_slab_across_the_way() -> void:
	var s: Array = _pair(9.0)
	var w: SimWorld = s[0]
	script_of(s[1]).tap(InputRecord.HEAVY)
	step(w, 60)
	var stones: Array[Cover] = _raised(w)
	eq(stones.size(), 1, "one slab")
	var o: CollisionWorld.Obstacle = stones[0].obstacle
	var size: Vector2 = Ground.RULES.slab_size
	check(w.collision.touches(o, o.center + Vector2(size.x * 0.5 - 0.02, 0), 0.01), "it reaches to its full width")
	check(not w.collision.touches(o, o.center + Vector2(size.x * 0.5 + 0.05, 0), 0.01), "and no further")
	check(not w.collision.touches(o, o.center + Vector2(0, size.y * 0.5 + 0.05), 0.01), "and is thin")
	check(not w.collision.segment_clear(Vector2(0.8, 0), Vector2(0.8, -9), Fighter.CHEST), "it stops a shot off to one side")


func test_what_a_slab_takes() -> void:
	var light: float = ElementRegistry.get_element(&"earth").moves[Sim.SLOT_LIGHT].damage
	var heavy: float = ElementRegistry.get_element(&"earth").moves[Sim.SLOT_HEAVY].damage
	eq(ceili(Ground.RULES.stone_durability / light), 8, "light hits")
	eq(ceili(Ground.RULES.stone_durability / heavy), 3, "heavies")


func test_a_sent_rock_breaks_a_fresh_slab_and_is_spent() -> void:
	var s: Array = _pair(12.0)
	var w: SimWorld = s[0]
	var a: Fighter = s[1]
	var b: Fighter = s[2]
	script_of(b).tap(InputRecord.HEAVY)
	step(w, 70)
	eq(_raised(w).size(), 1, "a slab in front of the target")
	script_of(a).tap(InputRecord.RANGED)
	step(w, 40)
	script_of(a).tap(InputRecord.RANGED)
	step(w, 80)
	eq(_raised(w).size(), 0, "rock and slab are both gone")
	eq(b.health, Fighter.MAX_HEALTH, "the slab was worth one block")


func test_the_other_stonewright_can_send_a_loose_rock() -> void:
	var s: Array = _pair(4.4)
	var w: SimWorld = s[0]
	var a: Fighter = s[1]
	var b: Fighter = s[2]
	script_of(b).tap(InputRecord.RANGED)
	step(w, 40)
	eq(_raised(w).size(), 1, "their rock is up")
	script_of(a).tap(InputRecord.RANGED)
	step(w, 80)
	eq(_raised(w).size(), 0, "and has been sent")
	check(b.health < Fighter.MAX_HEALTH, "at the one who raised it")
	eq(a.breath, Fighter.MAX_BREATH, "sending is free")


func test_a_slab_cannot_be_sent() -> void:
	var s: Array = _pair(9.0)
	var w: SimWorld = s[0]
	script_of(s[1]).tap(InputRecord.HEAVY)
	step(w, 70)
	script_of(s[1]).tap(InputRecord.RANGED)
	step(w, 10)
	check((s[1] as Fighter).breath < Fighter.MAX_BREATH - 20.0, "a new rock is paid for")
	eq(_raised(w).filter(func(c: Cover) -> bool: return c.rooted).size(), 1, "the slab stays")


func test_ground_swell_goes_through_raised_stone_and_not_through_pillars() -> void:
	var w: SimWorld = make_world()
	var a: Fighter = add_fighter(w, &"earth", Vector2.ZERO)
	add_fighter(w, &"earth", Vector2(12, 12))
	Cover.spawn_raised(w, Vector2(0, -3), 0.7, 1.4, 30.0, 6000, 1, Vector2(1.0, 0.3), 0.0)
	script_of(a).held.aim = Vector2(0, -1)
	script_of(a).tap(InputRecord.MOBILITY)
	step(w, 30)
	near(a.pos.z, -a.element.moves[Sim.SLOT_MOBILITY].reach, 0.4, "straight through")
	a.reset_for_round(Vector2(8, 0), Vector2(0, -1))
	w.collision.add_circle(Vector2(8, -3), 0.9, 4.0)
	script_of(a).tap(InputRecord.MOBILITY)
	step(w, 30)
	check(a.pos.z > -2.0 or absf(a.pos.x - 8.0) > 1.0, "a pillar still stops it, at %s" % a.pos)


func test_getting_up_is_safe_until_you_attack() -> void:
	var s: Array = _pair(5.0)
	var w: SimWorld = s[0]
	var a: Fighter = s[1]
	var b: Fighter = s[2]
	var h: HitInfo = _blow(a)
	h.lift = 7.0
	h.hitstun = 10
	b.receive_hit(h)
	step(w, 20)
	eq(b.status, Fighter.Status.HITSTUN, "still in the air: not up yet")
	while b.status == Fighter.Status.HITSTUN and w.tick < 200:
		step(w)
	check(b.is_grounded(), "back on the floor")
	eq(b.receive_hit(_blow(a)), HitInfo.Result.IGNORED, "nothing lands while getting up")
	script_of(b).tap(InputRecord.LIGHT)
	step(w, 2)
	eq(b.receive_hit(_blow(a)), HitInfo.Result.HIT, "attacking gives that up")


func test_focus_fills_at_eighty_points() -> void:
	near(80.0 * Fighter.FOCUS_PER_DEALT, Fighter.MAX_FOCUS, 0.001, "dealt")
	near(160.0 * Fighter.FOCUS_PER_TAKEN, Fighter.MAX_FOCUS, 0.001, "taken")


func test_two_perfect_guards_do_not_answer_each_other_for_ever() -> void:
	var w: SimWorld = make_world()
	var a: Fighter = add_fighter(w, &"earth", Vector2(0, 1.2))
	var b: Fighter = add_fighter(w, &"earth", Vector2(0, -1.2), -1, Vector2(0, 1))
	script_of(a).held.aim = Vector2(0, -1)
	script_of(b).held.aim = Vector2(0, 1)
	step(w, 30)
	script_of(a).tap(InputRecord.LIGHT)
	step(w, 9)
	script_of(b).held.buttons = InputRecord.GUARD
	step(w, 5)
	script_of(a).held.buttons = InputRecord.GUARD
	step(w, 120)
	var met: int = events_of(w, CombatEvent.Type.PERFECT_GUARD).size()
	check(met <= 1, "%d perfect guards" % met)
