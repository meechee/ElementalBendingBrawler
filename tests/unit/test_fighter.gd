extends TestCase

const FRONT := Vector2(0, -1.6)


func _duel(attacker_element: StringName = &"water", gap: Vector2 = FRONT) -> Array:
	var w: SimWorld = make_world()
	var a: Fighter = add_fighter(w, attacker_element, Vector2.ZERO)
	var b: Fighter = add_fighter(w, &"water", gap, -1, Vector2(0, 1))
	return [w, a, b]


func test_walks_at_walk_speed() -> void:
	var w: SimWorld = make_world()
	var f: Fighter = add_fighter(w, &"water", Vector2.ZERO)
	script_of(f).held.move = Vector2(1, 0)
	script_of(f).held.aim = Vector2(0, -1)
	script_of(f).held.squared = true
	step(w, 12)
	var from: float = f.pos.x
	check(from > 0.6 and from < 1.0, "a moment to get going, %.2f m in the first fifth of a second" % from)
	step(w, 60)
	near(f.pos.x - from, Fighter.WALK_SPEED, 0.05, "one second of walking sideways")
	near(f.pos.z, 0.0, 0.001, "straight line")
	eq(f.run_ticks, 0, "square to the aim, sideways is never a run")
	check(f.facing.distance_to(Vector2(0, -1)) < 0.01, "and it stays square")
	script_of(f).held.move = Vector2.ZERO
	from = f.pos.x
	step(w, 30)
	check(f.pos.x - from < 0.4, "it stops short, %.2f m" % (f.pos.x - from))


func test_the_body_faces_where_it_walks() -> void:
	var w: SimWorld = make_world()
	var f: Fighter = add_fighter(w, &"earth", Vector2.ZERO)
	var hands: ScriptedInputSource = script_of(f)
	hands.held.aim = Vector2(0, -1)
	for way: Vector2 in [Vector2(1, 0), Vector2(0, 1), Vector2(-1, 0), Vector2(0, -1), Vector2(1, 1).normalized()]:
		hands.held.move = way
		step(w, 30)
		check(f.facing.distance_to(way) < 0.02, "walking %s it faces %s" % [way, f.facing])
		check(Vector2(f.vel.x, f.vel.z).normalized().distance_to(way) < 0.02, "and goes there")
	check(f.is_running(), "a run may bend")
	# An about-turn is an easy one, not a flip.
	hands.held.move = Vector2(-1, -1).normalized()
	hands.held.move = -f.facing
	var before: Vector2 = f.facing
	step(w, 1)
	check(absf(before.angle_to(f.facing)) <= deg_to_rad(Fighter.TURN_MOST) + 0.001, "it comes round a bit at a time")
	step(w, 22)
	check(f.facing.distance_to(-before) < 0.02, "and is round in a third of a second")
	hands.held.move = Vector2.ZERO
	step(w, 60)
	check(f.facing.distance_to(-before) < 0.02, "standing still it stays as it was, whatever the aim")


func test_attacks_and_guard_go_where_it_aims_from_any_side() -> void:
	for button: int in [InputRecord.LIGHT, InputRecord.HEAVY, InputRecord.GUARD]:
		var w: SimWorld = make_world()
		var f: Fighter = add_fighter(w, &"earth", Vector2.ZERO)
		var hands: ScriptedInputSource = script_of(f)
		hands.held.aim = Vector2(0, -1)
		hands.held.move = Vector2(0, 1)
		step(w, 40)
		check(f.facing.distance_to(Vector2(0, 1)) < 0.01, "running with its back to the aim")
		if button == InputRecord.GUARD:
			hands.held.buttons = button
		else:
			hands.tap(button)
		step(w, 2)
		check(f.facing.distance_to(Vector2(0, -1)) < 0.01, "button %d turns it to the aim at once" % button)
		if button != InputRecord.LIGHT:
			continue
		check(f.current_slot == Sim.SLOT_LIGHT and f.run_ticks == 0, "over the shoulder costs the run")
		while f.status == Fighter.Status.MOVE:
			step(w)
		check( f.facing.distance_to(Vector2(0, -1)) < 0.01,
			"square to the aim to the end of it")
		step(w, Fighter.SQUARE_TICKS + 24)
		check(f.facing.distance_to(Vector2(0, 1)) < 0.02, "then turns back to where it was going")


func test_a_dash_goes_and_faces_any_way() -> void:
	for way: Vector2 in [Vector2(1, 0), Vector2(0, 1), Vector2(-1, 0)]:
		var w: SimWorld = make_world()
		var f: Fighter = add_fighter(w, &"earth", Vector2.ZERO)
		var hands: ScriptedInputSource = script_of(f)
		hands.held.aim = Vector2(0, -1)
		hands.held.move = way
		hands.tap(InputRecord.MOBILITY)
		step(w, 12)
		check(f.pos2().normalized().distance_to(way) < 0.01 and f.pos2().length() > 1.5, "dashed %s" % way)
		check(f.facing.distance_to(way) < 0.01, "facing that way")


func test_heading_forwards_becomes_a_run() -> void:
	var w: SimWorld = make_world()
	var f: Fighter = add_fighter(w, &"earth", Vector2(0, 12))
	var hands: ScriptedInputSource = script_of(f)
	hands.held.move = Vector2(0, -1)
	hands.held.aim = Vector2(0, -1)
	step(w, Fighter.RUN_UP + 1)
	near(-f.vel.z, f.walk_speed() * Fighter.RUN_SCALE, 0.01, "a full run")
	check(f.is_running(), "and it knows")
	# Throwing small stones keeps the pace.
	hands.tap(InputRecord.LIGHT)
	step(w, 8)
	eq(f.current_slot, Sim.SLOT_LIGHT, "throwing")
	check(-f.vel.z > f.walk_speed(), "still faster than a walk, %.1f" % -f.vel.z)
	step(w, 40)
	check(f.is_running(), "and running on afterwards")
	# Square to the aim, backwards is a walk.
	hands.held.move = Vector2(0, 1)
	hands.held.squared = true
	step(w, 30)
	near(f.vel.z, f.walk_speed(), 0.01, "backing off is a walk")


func test_a_run_into_a_planted_move_skids_to_a_stop() -> void:
	var w: SimWorld = make_world()
	var f: Fighter = add_fighter(w, &"earth", Vector2(0, 12))
	script_of(f).held.move = Vector2(0, -1)
	script_of(f).held.aim = Vector2(0, -1)
	step(w, 40)
	script_of(f).tap(InputRecord.HEAVY)
	step(w, 1)
	var from: float = f.pos.z
	step(w, 24)
	eq(f.current_slot, Sim.SLOT_HEAVY, "heaving")
	var slid: float = from - f.pos.z
	check(slid > 0.5 and slid < 1.4, "skidded %.2f m" % slid)
	near(f.vel.length(), 0.0, 0.001, "and stands still for the heave")


func test_a_dash_runs_straight_on() -> void:
	var w: SimWorld = make_world()
	var f: Fighter = add_fighter(w, &"earth", Vector2(0, 12))
	script_of(f).held.move = Vector2(0, -1)
	script_of(f).held.aim = Vector2(0, -1)
	script_of(f).tap(InputRecord.MOBILITY)
	step(w, f.moves[Sim.SLOT_MOBILITY].total_ticks() + 2)
	eq(f.status, Fighter.Status.FREE, "the dash is over")
	near(-f.vel.z, f.walk_speed() * Fighter.RUN_SCALE, 0.4, "at a run at once")


func _throw_at(w: SimWorld, victim: Fighter, by: Fighter, speed: float) -> void:
	var hit := HitInfo.new()
	hit.source = by.slot
	hit.damage = 10.0
	hit.knockback = speed
	hit.lift = 5.0
	hit.hitstun = 20
	hit.direction = (victim.pos2() - by.pos2()).normalized()
	victim.receive_hit(hit)
	step(w, 30)


func test_thrown_into_stone_hurts_and_cracks_it() -> void:
	var w: SimWorld = make_world()
	var by: Fighter = add_fighter(w, &"earth", Vector2(0, 2))
	var f: Fighter = add_fighter(w, &"earth", Vector2.ZERO)
	var stone: Cover = Cover.spawn_raised(w, Vector2(0, -2), 0.6, 1.3, 30.0, 700, by.slot)
	_throw_at(w, f, by, 15.0)
	near(f.health, Fighter.MAX_HEALTH - 10.0 - Fighter.SLAM_DAMAGE, 0.001, "the blow and the stone")
	near(stone.durability, 30.0 - Fighter.SLAM_STONE, 0.001, "the stone took some of it")
	eq(stone.state, Cover.State.CRACKED, "and cracked")
	var slams: Array[CombatEvent] = events_of(w, CombatEvent.Type.HIT).filter(
		func(e: CombatEvent) -> bool: return e.move_id == &"slam")
	eq(slams.size(), 1, "once")
	eq(slams[0].source, by.slot, "and it counts for whoever threw them")


func test_a_blow_that_lands_can_be_followed_with_a_dash() -> void:
	for lands: bool in [true, false]:
		var w: SimWorld = make_world()
		var f: Fighter = add_fighter(w, &"earth", Vector2(0, 8))
		add_fighter(w, &"earth", Vector2(0, 6 if lands else -8), -1, Vector2(0, 1))
		script_of(f).held.aim = Vector2(0, -1)
		script_of(f).tap(InputRecord.HEAVY)
		step(w, 28)
		eq(f.current_slot, Sim.SLOT_HEAVY, "still heaving")
		eq(f.landed, lands, "landed")
		script_of(f).tap(InputRecord.MOBILITY)
		step(w, 10)
		eq(f.current_slot, Sim.SLOT_MOBILITY if lands else Sim.SLOT_HEAVY, "after the dash button")
		step(w, 6)
		eq(f.current_slot, Sim.SLOT_MOBILITY, "a miss lets go later")


func test_a_soft_push_into_stone_does_nothing() -> void:
	var w: SimWorld = make_world()
	var by: Fighter = add_fighter(w, &"earth", Vector2(0, 2))
	var f: Fighter = add_fighter(w, &"earth", Vector2.ZERO)
	Cover.spawn_raised(w, Vector2(0, -1.4), 0.6, 1.3, 30.0, 700, by.slot)
	_throw_at(w, f, by, 6.0)
	near(f.health, Fighter.MAX_HEALTH - 10.0, 0.001, "only the blow")


func test_diagonal_input_is_no_faster() -> void:
	var w: SimWorld = make_world()
	var f: Fighter = add_fighter(w, &"water", Vector2.ZERO)
	script_of(f).held.move = Vector2(1, 1)
	script_of(f).held.aim = Vector2(1, -1)
	script_of(f).held.squared = true
	step(w, 20)
	near(Vector2(f.vel.x, f.vel.z).length(), Fighter.WALK_SPEED, 0.01, "a full diagonal stick still walks at walk speed")


func test_trades_walk_at_different_speeds() -> void:
	var w: SimWorld = make_world()
	var earth: Fighter = add_fighter(w, &"earth", Vector2(0, -5))
	var air: Fighter = add_fighter(w, &"air", Vector2(0, 5))
	script_of(earth).held.move = Vector2(1, 0)
	script_of(air).held.move = Vector2(1, 0)
	step(w, 60)
	check(air.pos.x > earth.pos.x + 1.0, "air %f should outpace earth %f" % [air.pos.x, earth.pos.x])


func test_cover_blocks_walking() -> void:
	var w: SimWorld = make_world()
	w.collision.add_box(Vector2(0, -3), Vector2(4, 0.4), 0.0, 1.2)
	var f: Fighter = add_fighter(w, &"fire", Vector2.ZERO)
	script_of(f).held.move = Vector2(0, -1)
	step(w, 120)
	near(f.pos.z, -3.0 + 0.4 + Fighter.RADIUS, 0.01, "stopped at the wall face")


func test_stays_inside_the_arena() -> void:
	var w: SimWorld = make_world()
	var f: Fighter = add_fighter(w, &"air", Vector2.ZERO)
	script_of(f).held.move = Vector2(0.6, 0.8)
	step(w, 600)
	near(f.pos2().length(), 18.0 - Fighter.RADIUS, 0.01, "held at the edge")


func test_squared_up_it_faces_the_aim_and_walks_the_stick() -> void:
	var w: SimWorld = make_world()
	var f: Fighter = add_fighter(w, &"water", Vector2.ZERO)
	script_of(f).held.move = Vector2(1, 0)
	script_of(f).held.aim = Vector2(0, 1)
	script_of(f).held.squared = true
	step(w, 15)
	check(f.facing.distance_to(Vector2(0, 1)) < 0.01, "faces the aim")
	check(f.pos.x > 0.5, "still walks the stick")


func test_fighters_do_not_overlap() -> void:
	var w: SimWorld = make_world()
	var a: Fighter = add_fighter(w, &"water", Vector2(-2, 0))
	var b: Fighter = add_fighter(w, &"water", Vector2(2, 0))
	script_of(a).held.move = Vector2(1, 0)
	script_of(b).held.move = Vector2(-1, 0)
	step(w, 120)
	check(a.pos2().distance_to(b.pos2()) >= Fighter.RADIUS * 2.0 - 0.01, "kept apart")


func test_light_strike_hits_an_enemy_in_front() -> void:
	var d: Array = _duel()
	var w: SimWorld = d[0]
	var a: Fighter = d[1]
	var b: Fighter = d[2]
	var light: MoveData = a.element.moves[Sim.SLOT_LIGHT]
	script_of(a).tap(InputRecord.LIGHT)
	step(w, light.startup + 1)
	eq(b.health, Fighter.MAX_HEALTH, "nothing lands during startup")
	step(w, 2)
	eq(b.health, Fighter.MAX_HEALTH - light.damage, "damage after startup")
	eq(b.status, Fighter.Status.HITSTUN, "target is stunned")
	var hits: Array[CombatEvent] = events_of(w, CombatEvent.Type.HIT)
	eq(hits.size(), 1, "one hit event, not one per active tick")
	eq(hits[0].source, a.slot, "source")
	eq(hits[0].target, b.slot, "target")
	eq(hits[0].move_id, light.id, "move id")
	step(w, 60)
	eq(a.status, Fighter.Status.FREE, "attacker recovers")
	eq(b.status, Fighter.Status.FREE, "target recovers")


func test_strike_misses_behind_and_out_of_reach() -> void:
	# Behind, beyond the ribbon's 3.5 m reach, and off to one side of its arc.
	for gap: Vector2 in [Vector2(0, 1.6), Vector2(0, -5.5), Vector2(2.2, 0.3)]:
		var d: Array = _duel(&"water", gap)
		script_of(d[1]).held.aim = Vector2(0, -1)
		script_of(d[1]).tap(InputRecord.LIGHT)
		step(d[0], 40)
		eq((d[2] as Fighter).health, Fighter.MAX_HEALTH, "no hit at %s" % gap)
		(d[0] as SimWorld).free()


func test_strike_does_not_pass_through_cover() -> void:
	var d: Array = _duel(&"water", Vector2(0, -1.9))
	(d[0] as SimWorld).collision.add_box(Vector2(0, -0.95), Vector2(2, 0.05), 0.0, 1.2)
	script_of(d[1]).tap(InputRecord.LIGHT)
	step(d[0], 40)
	eq((d[2] as Fighter).health, Fighter.MAX_HEALTH, "wall between them")


func test_teammates_are_safe_unless_friendly_fire() -> void:
	for ff: bool in [false, true]:
		var w: SimWorld = make_world()
		w.friendly_fire = ff
		var a: Fighter = add_fighter(w, &"water", Vector2.ZERO, 0)
		var mate: Fighter = add_fighter(w, &"water", FRONT, 0)
		script_of(a).tap(InputRecord.LIGHT)
		step(w, 40)
		check((mate.health < Fighter.MAX_HEALTH) == ff, "friendly fire %s" % ff)
		w.free()


func test_knockback_pushes_and_stun_blocks_actions() -> void:
	var d: Array = _duel()
	var w: SimWorld = d[0]
	var b: Fighter = d[2]
	var start_z: float = b.pos.z
	script_of(d[1]).tap(InputRecord.LIGHT)
	step(w, 14)
	script_of(b).held.move = Vector2(1, 0)
	script_of(b).tap(InputRecord.LIGHT)
	step(w, 8)
	check(b.pos.z < start_z - 0.05, "pushed away from the attacker")
	near(b.pos.x, 0.0, 0.05, "cannot walk while stunned")
	eq(b.status, Fighter.Status.HITSTUN, "still stunned")
	eq(events_of(w, CombatEvent.Type.MOVE_STARTED).size(), 1, "stunned fighter started no move")


func test_hit_pause_freezes_both_fighters() -> void:
	var d: Array = _duel()
	var w: SimWorld = d[0]
	var a: Fighter = d[1]
	var b: Fighter = d[2]
	script_of(a).tap(InputRecord.LIGHT)
	while b.health == Fighter.MAX_HEALTH and w.tick < 60:
		step(w)
	eq(a.hit_pause, a.element.moves[Sim.SLOT_LIGHT].hit_pause, "attacker pauses")
	eq(b.hit_pause, a.element.moves[Sim.SLOT_LIGHT].hit_pause, "target pauses")
	var frozen: Vector3 = b.pos
	step(w, 2)
	eq(b.pos, frozen, "target holds still during the pause")


func test_heavy_costs_breath_and_needs_it() -> void:
	var d: Array = _duel()
	var w: SimWorld = d[0]
	var a: Fighter = d[1]
	var heavy: MoveData = a.element.moves[Sim.SLOT_HEAVY]
	script_of(a).tap(InputRecord.HEAVY)
	step(w, 3)
	near(a.breath, Fighter.MAX_BREATH - heavy.breath_cost, 0.001, "breath spent")
	step(w, heavy.total_ticks() + 5)
	near((d[2] as Fighter).health, Fighter.MAX_HEALTH - heavy.damage, 0.001, "heavy damage")
	w.ground.clear()  # the wave wets the floor, and that ground lowers the price
	a.breath = heavy.breath_cost - 1.0
	var before: int = events_of(w, CombatEvent.Type.MOVE_STARTED).size()
	script_of(a).tap(InputRecord.HEAVY)
	step(w, 3)
	eq(events_of(w, CombatEvent.Type.MOVE_STARTED).size(), before, "no heavy without breath")


func test_breath_refills_after_a_pause() -> void:
	var w: SimWorld = make_world()
	var f: Fighter = add_fighter(w, &"water", Vector2.ZERO)
	script_of(f).tap(InputRecord.MOBILITY)
	step(w, 2)
	var spent: float = f.breath
	check(spent < Fighter.MAX_BREATH, "dash spent breath")
	step(w, Fighter.BREATH_DELAY - 2)
	near(f.breath, spent, 0.001, "no refill for half a second")
	step(w, 62)
	near(f.breath, spent + 20.0, 0.7, "then 20 a second")
	step(w, 600)
	eq(f.breath, Fighter.MAX_BREATH, "capped")


func test_dash_covers_its_distance() -> void:
	var w: SimWorld = make_world()
	var f: Fighter = add_fighter(w, &"water", Vector2.ZERO)
	var dash: MoveData = f.element.moves[Sim.SLOT_MOBILITY]
	script_of(f).held.move = Vector2(1, 0)
	script_of(f).tap(InputRecord.MOBILITY)
	# Up to where it stops being a dash: with the stick held it runs on.
	step(w, dash.startup + dash.active + 1)
	check(f.pos.x > dash.reach - 0.3 and f.pos.x < dash.reach + 0.6, "dashed about %s m, got %f" % [dash.reach, f.pos.x])


func test_guard_cuts_damage_and_drains_breath() -> void:
	var d: Array = _duel()
	var w: SimWorld = d[0]
	var b: Fighter = d[2]
	var light: MoveData = (d[1] as Fighter).element.moves[Sim.SLOT_LIGHT]
	script_of(b).held.buttons = InputRecord.GUARD
	script_of(d[1]).tap(InputRecord.LIGHT)
	step(w, 20)
	near(b.health, Fighter.MAX_HEALTH - light.damage * 0.3, 0.001, "70 percent blocked")
	check(b.breath < Fighter.MAX_BREATH - light.damage * 0.7 + 0.01, "blocking cost breath")
	eq(events_of(w, CombatEvent.Type.GUARD).size(), 1, "guard event")
	eq(events_of(w, CombatEvent.Type.HIT).size(), 0, "not a clean hit")
	check(b.status != Fighter.Status.HITSTUN, "guard prevents stun")


func test_guard_does_not_cover_the_back() -> void:
	var w: SimWorld = make_world()
	var a: Fighter = add_fighter(w, &"water", Vector2.ZERO)
	var b: Fighter = add_fighter(w, &"water", FRONT, -1, Vector2(0, -1))
	script_of(b).held.buttons = InputRecord.GUARD
	script_of(a).tap(InputRecord.LIGHT)
	step(w, 20)
	near(b.health, Fighter.MAX_HEALTH - a.element.moves[Sim.SLOT_LIGHT].damage, 0.001, "hit from behind lands in full")


func test_heavy_breaks_guard() -> void:
	var d: Array = _duel()
	var w: SimWorld = d[0]
	var b: Fighter = d[2]
	var heavy: MoveData = (d[1] as Fighter).element.moves[Sim.SLOT_HEAVY]
	script_of(b).held.buttons = InputRecord.GUARD
	script_of(d[1]).tap(InputRecord.HEAVY)
	step(w, heavy.startup + 4)
	near(b.health, Fighter.MAX_HEALTH - heavy.damage, 0.001, "full damage through guard")
	eq(events_of(w, CombatEvent.Type.GUARD_BREAK).size(), 1, "guard break event")
	check(b.stun_ticks > heavy.hitstun, "a broken guard is stunned for longer")


func test_guard_breaks_when_breath_runs_out() -> void:
	var d: Array = _duel()
	var b: Fighter = d[2]
	script_of(b).held.buttons = InputRecord.GUARD
	b.breath = 2.0
	script_of(d[1]).tap(InputRecord.LIGHT)
	step(d[0], 16)
	eq(events_of(d[0], CombatEvent.Type.GUARD_BREAK).size(), 1, "break")
	eq(b.status, Fighter.Status.HITSTUN, "stunned")


func test_knockout_at_zero_health() -> void:
	var d: Array = _duel()
	var w: SimWorld = d[0]
	var a: Fighter = d[1]
	var b: Fighter = d[2]
	var downed: Array[Fighter] = []
	b.knocked_out.connect(func(f: Fighter) -> void: downed.append(f))
	b.health = 3.0
	script_of(a).tap(InputRecord.LIGHT)
	step(w, 20)
	eq(b.health, 0.0, "health floors at zero")
	check(b.is_knocked_out(), "knocked out")
	eq(downed, [b] as Array[Fighter], "signal once")
	eq(events_of(w, CombatEvent.Type.KNOCKOUT).size(), 1, "event")
	step(w, 40)
	script_of(a).tap(InputRecord.LIGHT)
	script_of(b).held.move = Vector2(1, 0)
	var x: float = b.pos.x
	step(w, 40)
	eq(events_of(w, CombatEvent.Type.HIT).size(), 1, "a downed fighter takes no more hits")
	near(b.pos.x, x, 0.001, "a downed fighter does not move")
	eq(w.living(), [a] as Array[Fighter], "one left standing")


func test_press_during_a_move_is_buffered() -> void:
	var w: SimWorld = make_world()
	var a: Fighter = add_fighter(w, &"water", Vector2.ZERO)
	var light: MoveData = a.element.moves[Sim.SLOT_LIGHT]
	var heavy: MoveData = a.element.moves[Sim.SLOT_HEAVY]
	script_of(a).tap(InputRecord.LIGHT)
	step(w, light.startup + 1)
	eq(a.status, Fighter.Status.MOVE, "still mid-strike")
	script_of(a).tap(InputRecord.LIGHT)
	step(w, light.total_ticks())
	eq(events_of(w, CombatEvent.Type.MOVE_STARTED).size(), 2, "a press once the blow is out comes out after it")
	step(w, 60)
	script_of(a).tap(InputRecord.HEAVY)
	step(w, 2)
	script_of(a).tap(InputRecord.LIGHT)
	step(w, heavy.total_ticks() + 4)
	eq(events_of(w, CombatEvent.Type.MOVE_STARTED).size(), 3, "a press made too early is forgotten")


func test_no_control_when_disabled() -> void:
	var w: SimWorld = make_world()
	var f: Fighter = add_fighter(w, &"fire", Vector2.ZERO)
	f.control_enabled = false
	script_of(f).held.move = Vector2(1, 0)
	script_of(f).held.buttons = InputRecord.LIGHT
	step(w, 30)
	eq(f.pos, Vector3.ZERO, "no movement")
	eq(events_of(w, CombatEvent.Type.MOVE_STARTED).size(), 0, "no moves")


func test_focus_fills_from_damage_dealt_and_taken() -> void:
	var d: Array = _duel()
	script_of(d[1]).tap(InputRecord.LIGHT)
	step(d[0], 20)
	var dmg: float = (d[1] as Fighter).element.moves[Sim.SLOT_LIGHT].damage
	near((d[1] as Fighter).focus, dmg * Fighter.FOCUS_PER_DEALT, 0.001, "attacker")
	near((d[2] as Fighter).focus, dmg * Fighter.FOCUS_PER_TAKEN, 0.001, "target")


func test_effect_state() -> void:
	var w: SimWorld = make_world()
	var f: Fighter = add_fighter(w, &"fire", Vector2.ZERO)
	eq(f.effect_state(), 0, "clean")
	f.health = 24.0
	eq(f.effect_state(), 1, "rough under a quarter health")
	f.focus = Fighter.MAX_FOCUS
	eq(f.effect_state(), 2, "bright at full focus")


func test_lift_launches_and_gravity_lands() -> void:
	# The Stonewright's heavy is the launcher: a slab erupting under the target.
	var d: Array = _duel(&"earth")
	var w: SimWorld = d[0]
	var b: Fighter = d[2]
	script_of(d[1]).tap(InputRecord.HEAVY)
	var peak: float = 0.0
	for i: int in 120:
		step(w)
		peak = maxf(peak, b.pos.y)
	check(peak > 0.15, "heavy lifts the target, peak %f" % peak)
	eq(b.pos.y, 0.0, "and they land")


func test_state_capture_matches_the_fighter() -> void:
	var d: Array = _duel()
	var a: Fighter = d[1]
	script_of(a).tap(InputRecord.LIGHT)
	step(d[0], 5)
	var s: FighterState = a.capture_state()
	eq(s.slot, a.slot, "slot")
	eq(s.position, a.pos, "position")
	eq(s.status, int(Fighter.Status.MOVE), "status")
	eq(s.move_slot, Sim.slot_index(Sim.SLOT_LIGHT), "move slot")
	check(s.move_tick > 0, "move tick")


func test_reset_for_round_restores_everything() -> void:
	var d: Array = _duel()
	var b: Fighter = d[2]
	script_of(d[1]).tap(InputRecord.HEAVY)
	step(d[0], 40)
	b.reset_for_round(Vector2(3, 4), Vector2(1, 0))
	eq(b.health, Fighter.MAX_HEALTH, "health")
	eq(b.breath, Fighter.MAX_BREATH, "breath")
	eq(b.status, Fighter.Status.FREE, "status")
	eq(b.pos, Vector3(3, 0, 4), "position")
	eq(b.knock, Vector2.ZERO, "knockback")
	eq(b.facing, Vector2(1, 0), "facing")
