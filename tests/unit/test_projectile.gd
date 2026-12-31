extends TestCase


func _range(element: StringName, target_at: Vector2 = Vector2(0, -8)) -> Array:
	var w: SimWorld = make_world()
	var a: Fighter = add_fighter(w, element, Vector2.ZERO)
	var b: Fighter = add_fighter(w, &"water", target_at, -1, Vector2(0, 1))
	script_of(a).held.aim = (target_at).normalized()
	return [w, a, b]


func _projectiles(w: SimWorld) -> Array[Projectile]:
	var out: Array[Projectile] = []
	for e: SimEntity in w.entities:
		if e is Projectile:
			out.append(e as Projectile)
	return out


func test_every_element_can_hit_at_range() -> void:
	for id: StringName in [&"water", &"air", &"fire"]:
		var r: Array = _range(id)
		var move: MoveData = (r[1] as Fighter).element.moves[Sim.SLOT_RANGED]
		script_of(r[1]).tap(InputRecord.RANGED)
		step(r[0], 120)
		check((r[2] as Fighter).health < Fighter.MAX_HEALTH, "%s ranged move never hit" % id)
		var hits: Array[CombatEvent] = events_of(r[0], CombatEvent.Type.HIT)
		check(not hits.is_empty() and hits[0].move_id == move.id and hits[0].element_id == id,
			"%s hit event names the move and element" % id)
		eq(_projectiles(r[0]).size(), 0, "%s projectiles are gone afterwards" % id)
		(r[0] as SimWorld).free()


func test_volley_counts_and_damage() -> void:
	for pair: Array in [[&"fire", 4], [&"water", 3], [&"air", 1]]:
		var r: Array = _range(pair[0], Vector2(0, -6))
		var move: MoveData = (r[1] as Fighter).element.moves[Sim.SLOT_RANGED]
		script_of(r[1]).tap(InputRecord.RANGED)
		step(r[0], 150)
		eq(events_of(r[0], CombatEvent.Type.HIT).size(), pair[1], "%s shots landed" % pair[0])
		near((r[2] as Fighter).health, Fighter.MAX_HEALTH - move.damage * int(pair[1]), 0.001, "%s total damage" % pair[0])
		(r[0] as SimWorld).free()


func test_cover_blocks_shots() -> void:
	for id: StringName in ElementRegistry.ids():
		var r: Array = _range(id)
		if id == &"air":
			# Its shot finds a way round a pillar, but not round this.
			(r[0] as SimWorld).collision.add_box(Vector2(0, -4.5), Vector2(5.0, 0.75), 0.0, 4.0)
		else:
			(r[0] as SimWorld).collision.add_circle(Vector2(0, -4.5), 0.75, 4.0)
		script_of(r[1]).tap(InputRecord.RANGED)
		step(r[0], 30)
		script_of(r[1]).tap(InputRecord.RANGED)
		step(r[0], 150)
		eq((r[2] as Fighter).health, Fighter.MAX_HEALTH, "%s shot through a pillar" % id)
		(r[0] as SimWorld).free()


func test_low_wall_blocks_shots_too() -> void:
	var r: Array = _range(&"fire")
	(r[0] as SimWorld).collision.add_box(Vector2(0, -4), Vector2(2.0, 0.4), 0.0, 1.2)
	script_of(r[1]).tap(InputRecord.RANGED)
	step(r[0], 120)
	eq((r[2] as Fighter).health, Fighter.MAX_HEALTH, "low wall is cover")


func test_shots_do_not_hit_owner_or_teammates() -> void:
	var w: SimWorld = make_world()
	var a: Fighter = add_fighter(w, &"fire", Vector2.ZERO, 0)
	var mate: Fighter = add_fighter(w, &"water", Vector2(0, -4), 0)
	var foe: Fighter = add_fighter(w, &"water", Vector2(0, -8), 1)
	script_of(a).held.aim = Vector2(0, -1)
	script_of(a).tap(InputRecord.RANGED)
	step(w, 120)
	eq(a.health, Fighter.MAX_HEALTH, "owner")
	eq(mate.health, Fighter.MAX_HEALTH, "teammate: shots pass by")
	check(foe.health < Fighter.MAX_HEALTH, "the enemy behind is hit")


func test_shots_fade_at_the_end_of_their_reach() -> void:
	var w: SimWorld = make_world()
	var a: Fighter = add_fighter(w, &"water", Vector2(0, 15))
	script_of(a).held.aim = Vector2(0, -1)
	script_of(a).tap(InputRecord.RANGED)
	var furthest: float = 0.0
	for i: int in 200:
		step(w)
		for p: Projectile in _projectiles(w):
			furthest = maxf(furthest, 15.0 - p.pos.z)
	var reach: float = a.element.moves[Sim.SLOT_RANGED].reach
	check(furthest > reach - 1.0 and furthest < reach + 1.5, "flew about %s m, got %f" % [reach, furthest])
	eq(_projectiles(w).size(), 0, "all gone")


func test_shots_stop_at_the_arena_edge() -> void:
	var w: SimWorld = make_world()
	var a: Fighter = add_fighter(w, &"fire", Vector2(0, -15))
	script_of(a).held.aim = Vector2(0, -1)
	script_of(a).tap(InputRecord.RANGED)
	for i: int in 120:
		step(w)
		for p: Projectile in _projectiles(w):
			check(p.pos.length() <= 18.0, "left the arena")
	eq(_projectiles(w).size(), 0, "gone")


func test_bent_reed_curves_with_the_stick() -> void:
	var ends: Array[float] = []
	for stick: float in [-1.0, 0.0, 1.0]:
		var w: SimWorld = make_world()
		var a: Fighter = add_fighter(w, &"air", Vector2(0, 10))
		script_of(a).held.aim = Vector2(0, -1)
		script_of(a).held.move = Vector2(stick, 0)
		script_of(a).tap(InputRecord.RANGED)
		var widest: float = 0.0
		var from: float = 0.0
		for i: int in 60:
			step(w)
			if a.current != null and a.current.phase() == 0:
				from = a.pos.x
			for p: Projectile in _projectiles(w):
				if absf(p.pos.x - from) > absf(widest):
					widest = p.pos.x - from
		ends.append(widest)
		w.free()
	check(ends[0] < -1.0, "stick left bends left, got %f" % ends[0])
	near(ends[1], 0.0, 0.01, "no stick flies straight")
	check(ends[2] > 1.0, "stick right bends right, got %f" % ends[2])


func test_bent_reed_can_reach_around_cover() -> void:
	var w: SimWorld = make_world()
	var a: Fighter = add_fighter(w, &"air", Vector2(0, 6))
	var b: Fighter = add_fighter(w, &"water", Vector2(0, -6))
	w.collision.add_circle(Vector2.ZERO, 0.4, 4.0)
	check(not w.collision.segment_clear(a.pos2(), b.pos2(), Fighter.CHEST), "no straight line")
	script_of(a).held.aim = Vector2(0, -1)
	script_of(a).tap(InputRecord.RANGED)
	# Lean on the stick only at the moment of release, so the shooter stays put.
	step(w, 14)
	script_of(a).held.move = Vector2(-1, 0)
	step(w, 3)
	script_of(a).held.move = Vector2.ZERO
	step(w, 120)
	check(b.health < Fighter.MAX_HEALTH, "a curved shot gets round a pillar a straight one cannot")


func test_air_pushes_harder_than_fire() -> void:
	var pushed: Dictionary[StringName, float] = {}
	for id: StringName in [&"air", &"fire"]:
		var r: Array = _range(id, Vector2(0, -6))
		script_of(r[1]).tap(InputRecord.RANGED)
		step(r[0], 150)
		pushed[id] = -6.0 - (r[2] as Fighter).pos.z
		(r[0] as SimWorld).free()
	check(pushed[&"air"] > pushed[&"fire"], "air %f, fire %f" % [pushed[&"air"], pushed[&"fire"]])


func test_a_guard_held_through_the_first_shot_stops_the_rest() -> void:
	# Nobody is locked in place by a whole volley because one of it landed.
	for id: StringName in [&"fire", &"water"]:
		var r: Array = _range(id, Vector2(0, -6))
		var w: SimWorld = r[0]
		var them: Fighter = r[2]
		var results: Array[HitInfo.Result] = []
		them.hit_received.connect(func(_h: HitInfo, result: HitInfo.Result) -> void: results.append(result))
		script_of(them).held.aim = Vector2(0, 1)
		script_of(r[1]).tap(InputRecord.RANGED)
		for i: int in 150:
			step(w)
			script_of(them).held.buttons = InputRecord.GUARD if not results.is_empty() else 0
		var shots: int = int((r[1] as Fighter).element.moves[Sim.SLOT_RANGED].params["count"])
		eq(results.size(), shots, "%s: every shot arrives" % id)
		eq(results[0], HitInfo.Result.HIT, "%s: the first lands" % id)
		for i: int in range(1, results.size()):
			eq(results[i], HitInfo.Result.GUARDED, "%s: shot %d meets a plain guard, not a perfect one" % [id, i + 1])
		w.free()


func test_ranged_costs_breath() -> void:
	for id: StringName in ElementRegistry.ids():
		var w: SimWorld = make_world()
		var a: Fighter = add_fighter(w, id, Vector2.ZERO)
		script_of(a).tap(InputRecord.RANGED)
		step(w, 3)
		near(a.breath, Fighter.MAX_BREATH - a.element.moves[Sim.SLOT_RANGED].breath_cost, 0.001, "%s cost" % id)
		w.free()


func test_being_hit_cancels_a_volley() -> void:
	var r: Array = _range(&"fire", Vector2(0, -1.6))
	script_of(r[1]).tap(InputRecord.RANGED)
	script_of(r[2]).tap(InputRecord.LIGHT)
	step(r[0], 200)
	check(events_of(r[0], CombatEvent.Type.HIT).size() < 5, "the strike interrupted the four-shot volley")
	check((r[1] as Fighter).health < Fighter.MAX_HEALTH, "the shooter was hit")
