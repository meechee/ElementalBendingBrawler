extends TestCase


func _arena() -> Array:
	var w: SimWorld = make_world()
	var arena := Arena.new()
	add_child(arena)
	arena.build(w, false)
	return [w, arena]


func test_low_wall_cracks_then_becomes_rubble() -> void:
	var a: Array = _arena()
	var w: SimWorld = a[0]
	var wall: Cover = (a[1] as Arena).add_box_cover(Cover.Kind.LOW_WALL, Vector2(0, -4), Vector2(2, 0.4), 0.0, 1.2, 60.0, 30.0)
	var states: Array[Cover.State] = []
	wall.state_changed.connect(func(s: Cover.State) -> void: states.append(s))
	wall.take_damage(29.0, 0)
	eq(wall.state, Cover.State.WHOLE, "31 left: whole")
	wall.take_damage(1.0, 0)
	eq(wall.state, Cover.State.CRACKED, "30 left: cracked")
	check(not w.collision.segment_clear(Vector2.ZERO, Vector2(0, -8), 1.0), "cracked cover still blocks")
	wall.take_damage(100.0, 0)
	eq(wall.state, Cover.State.RUBBLE, "rubble")
	check(w.collision.segment_clear(Vector2.ZERO, Vector2(0, -8), 1.0), "rubble blocks nothing")
	eq(states, [Cover.State.CRACKED, Cover.State.RUBBLE] as Array[Cover.State], "state signals")
	eq(events_of(w, CombatEvent.Type.COVER_CHANGED).size(), 2, "events")
	wall.take_damage(10.0, 0)
	eq(events_of(w, CombatEvent.Type.COVER_CHANGED).size(), 2, "rubble takes no more damage")


func test_pillar_never_breaks() -> void:
	var a: Array = _arena()
	var pillar: Cover = (a[1] as Arena).add_round_cover(Cover.Kind.PILLAR, Vector2(0, -4), 0.75, 4.0)
	pillar.take_damage(100000.0, 0)
	eq(pillar.state, Cover.State.WHOLE, "unbreakable")
	check(pillar.is_solid(), "solid")


func test_shots_wear_cover_down() -> void:
	var a: Array = _arena()
	var w: SimWorld = a[0]
	var wall: Cover = (a[1] as Arena).add_box_cover(Cover.Kind.LOW_WALL, Vector2(0, -4), Vector2(2, 0.4), 0.0, 1.2, 60.0, 30.0)
	var f: Fighter = add_fighter(w, &"fire", Vector2.ZERO)
	script_of(f).held.aim = Vector2(0, -1)
	script_of(f).tap(InputRecord.RANGED)
	step(w, 90)
	near(wall.durability, 60.0 - 6.0 * 4, 0.001, "four sparks of 6")


func test_boulder_comes_back_after_thirty_seconds() -> void:
	var a: Array = _arena()
	var w: SimWorld = a[0]
	var boulder: Cover = (a[1] as Arena).add_round_cover(Cover.Kind.BOULDER, Vector2(0, -4), 0.95, 1.8, 40.0, 20.0, 30 * Sim.TICK_RATE)
	boulder.take_damage(40.0, 0)
	eq(boulder.state, Cover.State.RUBBLE, "broken")
	step(w, 30 * Sim.TICK_RATE - 1)
	eq(boulder.state, Cover.State.RUBBLE, "not yet")
	step(w, 2)
	eq(boulder.state, Cover.State.WHOLE, "back")
	eq(boulder.durability, 40.0, "at full strength")
	check(not w.collision.segment_clear(Vector2.ZERO, Vector2(0, -8), 1.0), "and blocking again")


func test_boulder_waits_for_a_fighter_to_step_off() -> void:
	var a: Array = _arena()
	var w: SimWorld = a[0]
	var boulder: Cover = (a[1] as Arena).add_round_cover(Cover.Kind.BOULDER, Vector2(0, -4), 0.95, 1.8, 40.0, 20.0, 120)
	boulder.take_damage(40.0, 0)
	var f: Fighter = add_fighter(w, &"water", Vector2(0, -4))
	step(w, 200)
	eq(boulder.state, Cover.State.RUBBLE, "does not reappear on top of a fighter")
	eq(f.pos2(), Vector2(0, -4), "fighter was not shoved")
	script_of(f).held.move = Vector2(1, 0)
	step(w, 120)
	eq(boulder.state, Cover.State.WHOLE, "returns once the spot is clear")


func test_round_reset_restores_cover_and_clears_raised_earth() -> void:
	var a: Array = _arena()
	var w: SimWorld = a[0]
	var wall: Cover = (a[1] as Arena).add_box_cover(Cover.Kind.LOW_WALL, Vector2(0, -4), Vector2(2, 0.4), 0.0, 1.2, 60.0, 30.0)
	wall.take_damage(60.0, 0)
	Cover.spawn_raised(w, Vector2(5, 5), 0.5, 1.3, 30.0, 6000, 0)
	eq(w.collision.obstacles.size(), 2, "wall and rock")
	w.reset_round()
	eq(wall.state, Cover.State.WHOLE, "wall is whole again")
	eq(wall.durability, 60.0, "full strength")
	eq(w.covers().size(), 1, "raised earth is gone")
	eq(w.collision.obstacles.size(), 1, "and out of the collision world")
