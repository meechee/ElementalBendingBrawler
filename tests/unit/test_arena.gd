extends TestCase


func _build() -> Array:
	var w: SimWorld = make_world()
	var arena := Quarrelstone.new()
	add_child(arena)
	arena.build(w, false)
	return [w, arena]


func test_cover_counts() -> void:
	var b: Array = _build()
	var counts: Dictionary[Cover.Kind, int] = {}
	for c: Cover in (b[0] as SimWorld).covers():
		counts[c.kind] = counts.get(c.kind, 0) + 1
	eq(counts.get(Cover.Kind.PILLAR, 0), 4, "three tall pillars and the brazier")
	eq(counts.get(Cover.Kind.LOW_WALL, 0), 6, "low walls")
	eq(counts.get(Cover.Kind.BOULDER, 0), 3, "boulders")
	eq((b[0] as SimWorld).collision.obstacles.size(), 13, "every piece is in the collision world")
	eq((b[0] as SimWorld).collision.arena_radius, 18.0, "36 m across")


func test_cover_numbers_match_the_bible() -> void:
	var b: Array = _build()
	for c: Cover in (b[0] as SimWorld).covers():
		match c.kind:
			Cover.Kind.LOW_WALL:
				eq(c.max_durability, 60.0, "wall durability")
				eq(c.crack_at, 30.0, "wall cracks at")
				eq(c.obstacle.height, 1.2, "wall height")
			Cover.Kind.BOULDER:
				eq(c.max_durability, 40.0, "boulder durability")
				eq(c.crack_at, 20.0, "boulder cracks at")
				eq(c.obstacle.height, 1.8, "boulder height")
				eq(c.respawn_ticks, 1800, "boulder returns after 30 s")
			Cover.Kind.PILLAR:
				eq(c.max_durability, 0.0, "pillars are unbreakable")
		check(not c.transient, "arena cover survives a round reset")


## True when moving every piece of cover by `move` lands each on a piece of
## the same shape and height: the arena looks the same afterwards.
func _unchanged_by(obstacles: Array[CollisionWorld.Obstacle], move: Callable, what: String) -> void:
	for o: CollisionWorld.Obstacle in obstacles:
		var moved: Vector2 = move.call(o.center)
		var found := false
		for other: CollisionWorld.Obstacle in obstacles:
			if other.shape != o.shape or other.center.distance_to(moved) > 0.001 \
					or not is_equal_approx(other.height, o.height):
				continue
			if o.shape == CollisionWorld.Shape.CIRCLE:
				found = is_equal_approx(other.radius, o.radius)
			else:
				# A wall must also lie the same way: one end lands on an end.
				var end: Vector2 = move.call(o.to_world(Vector2(o.half_extents.x, 0)))
				found = end.distance_to(other.to_world(Vector2(other.half_extents.x, 0))) < 0.001 \
					or end.distance_to(other.to_world(Vector2(-other.half_extents.x, 0))) < 0.001
		check(found, "%s: piece at %s has no twin" % [what, o.center])


func test_every_start_is_as_good_as_any_other() -> void:
	var b: Array = _build()
	var obstacles: Array[CollisionWorld.Obstacle] = (b[0] as SimWorld).collision.obstacles
	var spawns: Array[Dictionary] = (b[1] as Arena).spawn_points(6)
	# A third of a turn carries the arena onto itself...
	_unchanged_by(obstacles, func(p: Vector2) -> Vector2: return p.rotated(TAU / 3.0), "a third of a turn")
	# ...and so does a mirror through the piece of cover between two
	# neighbours. Between them these carry any start onto any other.
	var a: Vector2 = spawns[0]["position"]
	var c: Vector2 = spawns[1]["position"]
	var axis: Vector2 = (a + c).normalized()
	var mirror: Callable = func(p: Vector2) -> Vector2: return axis * 2.0 * p.dot(axis) - p
	_unchanged_by(obstacles, mirror, "mirror between neighbours")
	check((mirror.call(a) as Vector2).distance_to(c) < 0.001, "the mirror swaps the two neighbours")
	for s: Dictionary in spawns:
		var p: Vector2 = s["position"]
		var twin := false
		for other: Dictionary in spawns:
			twin = twin or (other["position"] as Vector2).distance_to(p.rotated(TAU / 3.0)) < 0.001
		check(twin, "start at %s has no twin a third of a turn round" % p)


func test_the_middle_is_open_floor() -> void:
	var b: Array = _build()
	for c: Cover in (b[0] as SimWorld).covers():
		if c.name == &"Brazier":
			continue
		check(c.obstacle.center.length() >= 6.5, "%s stands in the middle, %s m out" % [c.name, c.obstacle.center.length()])


func test_everyone_starts_behind_a_wall() -> void:
	var b: Array = _build()
	var c: CollisionWorld = (b[0] as SimWorld).collision
	for s: Dictionary in (b[1] as Arena).spawn_points(6):
		var p: Vector2 = s["position"]
		check(not c.segment_clear(p, p + (s["facing"] as Vector2) * 5.0, Fighter.CHEST), "start at %s has no wall in front" % p)
		check(c.segment_clear(p, p + (s["facing"] as Vector2) * 5.0, 1.6), "and it can be seen over")


func test_walls_lie_across_the_way_to_the_centre() -> void:
	var b: Array = _build()
	for c: Cover in (b[0] as SimWorld).covers():
		if c.kind != Cover.Kind.LOW_WALL:
			continue
		var o: CollisionWorld.Obstacle = c.obstacle
		var along: Vector2 = (o.to_world(Vector2(1, 0)) - o.center).normalized()
		near(along.dot(o.center.normalized()), 0.0, 0.001, "%s is square to the centre line" % c.name)


func test_spawn_points_for_every_head_count() -> void:
	var b: Array = _build()
	var c: CollisionWorld = (b[0] as SimWorld).collision
	for n: int in range(2, 7):
		var spawns: Array[Dictionary] = (b[1] as Arena).spawn_points(n)
		eq(spawns.size(), n, "%d spawns" % n)
		for i: int in spawns.size():
			var p: Vector2 = spawns[i]["position"]
			near(p.length(), Quarrelstone.SPAWN_RADIUS, 0.001, "same distance from the centre")
			eq(c.resolve_circle(p, Fighter.RADIUS, 0.0), p, "spawn %d of %d is not inside cover" % [i, n])
			check((spawns[i]["facing"] as Vector2).dot(-p.normalized()) > 0.999, "faces the centre")
			for j: int in range(i + 1, spawns.size()):
				check(p.distance_to(spawns[j]["position"]) > 10.0, "spawns are well apart")
	eq((b[1] as Arena).spawn_points(7).size(), 0, "no layout for seven")
	eq((b[1] as Arena).spawn_points(1).size(), 0, "no layout for one")


func test_duel_spawns_are_opposite_and_out_of_sight() -> void:
	var b: Array = _build()
	var spawns: Array[Dictionary] = (b[1] as Arena).spawn_points(2)
	var p0: Vector2 = spawns[0]["position"]
	var p1: Vector2 = spawns[1]["position"]
	check(p0.distance_to(-p1) < 0.001, "opposite each other")
	check(not (b[0] as SimWorld).collision.segment_clear(p0, p1, Fighter.CHEST), "cover stands between them")


func test_nobody_starts_in_a_line_of_fire() -> void:
	var b: Array = _build()
	var spawns: Array[Dictionary] = (b[1] as Arena).spawn_points(6)
	var exposed: int = 0
	for i: int in 6:
		for j: int in range(i + 1, 6):
			if (b[0] as SimWorld).collision.segment_clear(spawns[i]["position"], spawns[j]["position"], Fighter.CHEST):
				exposed += 1
	check(exposed <= 6, "at most neighbours see each other at the start, got %d pairs" % exposed)


func test_walking_out_from_a_spawn_reaches_the_edge_and_stops() -> void:
	var b: Array = _build()
	var w: SimWorld = b[0]
	var p: Vector2 = (b[1] as Arena).spawn_points(2)[0]["position"]
	var f: Fighter = add_fighter(w, &"air", p)
	script_of(f).held.move = p.normalized()
	step(w, 300)
	near(f.pos2().length(), 18.0 - Fighter.RADIUS, 0.01, "held by the cistern wall")


func test_visual_build_makes_nodes_for_every_cover_state() -> void:
	var w: SimWorld = make_world()
	var arena := Quarrelstone.new()
	add_child(arena)
	arena.build(w, true)
	for c: Cover in w.covers():
		check(c.get_node_or_null(^"Whole") != null, "%s has a whole drawing" % c.name)
		if c.max_durability > 0.0:
			check(c.get_node_or_null(^"Cracked") != null and c.get_node_or_null(^"Rubble") != null,
				"%s has cracked and rubble drawings" % c.name)
	check(arena.get_node_or_null(^"Sun") != null and arena.get_node_or_null(^"Floor") != null
		and arena.get_node_or_null(^"Skyline") != null, "scenery is built")
	var wall: Cover = w.covers().filter(func(c: Cover) -> bool: return c.kind == Cover.Kind.LOW_WALL)[0]
	wall.take_damage(35.0, 0)
	check((wall.get_node(^"Cracked") as Node3D).visible and not (wall.get_node(^"Whole") as Node3D).visible, "cracked drawing shows")
	wall.take_damage(35.0, 0)
	check((wall.get_node(^"Rubble") as Node3D).visible and not (wall.get_node(^"Cracked") as Node3D).visible, "rubble drawing shows")
