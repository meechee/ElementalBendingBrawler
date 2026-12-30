extends TestCase


func test_circle_is_pushed_out_of_a_circle() -> void:
	var c := CollisionWorld.new()
	c.add_circle(Vector2.ZERO, 1.0, 2.0)
	var p: Vector2 = c.resolve_circle(Vector2(0.5, 0), 0.5, 0.0)
	near(p.length(), 1.5, 0.0001, "distance from centre")
	eq(c.resolve_circle(Vector2(3, 0), 0.5, 0.0), Vector2(3, 0), "clear point untouched")


func test_circle_is_pushed_out_of_a_turned_box() -> void:
	var c := CollisionWorld.new()
	var o: CollisionWorld.Obstacle = c.add_box(Vector2(2, 2), Vector2(2.0, 0.4), PI / 4.0, 1.2)
	for start: Vector2 in [Vector2(2, 2), Vector2(2.3, 2.1), Vector2(1.2, 1.4), Vector2(3.5, 3.3)]:
		var p: Vector2 = c.resolve_circle(start, 0.45, 0.0)
		var l: Vector2 = o.to_local(p)
		var closest := Vector2(clampf(l.x, -2.0, 2.0), clampf(l.y, -0.4, 0.4))
		check(l.distance_to(closest) >= 0.45 - 0.001, "still overlapping from %s" % start)


func test_arena_edge_contains() -> void:
	var c := CollisionWorld.new()
	c.arena_radius = 18.0
	near(c.resolve_circle(Vector2(30, 0), 0.45, 0.0).length(), 17.55, 0.0001, "clamped")
	near(c.move_circle(Vector2(17, 0), Vector2(5, 0), 0.45, 0.0).length(), 17.55, 0.0001, "walk into edge")


func test_moving_slides_along_a_wall() -> void:
	var c := CollisionWorld.new()
	c.add_box(Vector2(0, -2), Vector2(5, 0.5), 0.0, 2.0)
	var p: Vector2 = c.move_circle(Vector2(0, 0), Vector2(1.0, -3.0), 0.45, 0.0)
	check(p.y >= -1.05 - 0.001, "did not pass through the wall, y=%f" % p.y)
	check(p.x > 0.9, "kept sliding sideways, x=%f" % p.x)


func test_fast_movement_does_not_tunnel() -> void:
	var c := CollisionWorld.new()
	c.add_box(Vector2(0, -3), Vector2(4, 0.1), 0.0, 2.0)
	var p: Vector2 = c.move_circle(Vector2(0, 0), Vector2(0, -12.0), 0.45, 0.0)
	check(p.y > -3.0, "stopped in front of a thin wall, y=%f" % p.y)


func test_sweep_hits_a_circle() -> void:
	var c := CollisionWorld.new()
	var o: CollisionWorld.Obstacle = c.add_circle(Vector2(0, -5), 1.0, 2.0)
	var hit: Dictionary = c.sweep_circle(Vector2.ZERO, Vector2(0, -10), 0.5, 1.0)
	check(not hit.is_empty(), "hit")
	near(hit["t"], 0.35, 0.0001, "t")
	eq(hit["obstacle"], o, "which")
	check((hit["normal"] as Vector2).distance_to(Vector2(0, 1)) < 0.001, "normal faces the shooter")
	eq(hit["wall"], false, "not the arena edge")


func test_sweep_hits_a_box_and_reports_the_face() -> void:
	var c := CollisionWorld.new()
	c.add_box(Vector2(5, 0), Vector2(0.5, 3), 0.0, 2.0)
	var hit: Dictionary = c.sweep_circle(Vector2.ZERO, Vector2(10, 0), 0.25, 1.0)
	near(hit["t"], 0.425, 0.0001, "t")
	check((hit["normal"] as Vector2).distance_to(Vector2(-1, 0)) < 0.001, "normal")


func test_sweep_misses() -> void:
	var c := CollisionWorld.new()
	c.add_circle(Vector2(3, -5), 1.0, 2.0)
	check(c.sweep_circle(Vector2.ZERO, Vector2(0, -10), 0.5, 1.0).is_empty(), "passes beside")
	check(c.sweep_circle(Vector2.ZERO, Vector2(0, 4), 0.5, 1.0).is_empty(), "going the other way")


func test_sweep_reaches_the_arena_edge() -> void:
	var c := CollisionWorld.new()
	var hit: Dictionary = c.sweep_circle(Vector2.ZERO, Vector2(40, 0), 0.5, 1.0)
	eq(hit["wall"], true, "arena edge")
	near((hit["point"] as Vector2).x, 17.5, 0.0001, "where")


func test_height_lets_things_pass_over_low_cover() -> void:
	var c := CollisionWorld.new()
	c.add_box(Vector2(0, -5), Vector2(2, 0.4), 0.0, 1.2)
	check(not c.sweep_circle(Vector2.ZERO, Vector2(0, -10), 0.3, 1.1).is_empty(), "chest height is blocked")
	check(c.sweep_circle(Vector2.ZERO, Vector2(0, -10), 0.3, 1.5).is_empty(), "above the wall passes")
	check(c.segment_clear(Vector2.ZERO, Vector2(0, -10), 1.5), "sight line above")
	check(not c.segment_clear(Vector2.ZERO, Vector2(0, -10), 1.1), "sight line blocked")


func test_disabled_and_removed_obstacles_block_nothing() -> void:
	var c := CollisionWorld.new()
	var o: CollisionWorld.Obstacle = c.add_circle(Vector2(0, -5), 1.0, 2.0)
	o.enabled = false
	check(c.sweep_circle(Vector2.ZERO, Vector2(0, -10), 0.5, 1.0).is_empty(), "disabled")
	o.enabled = true
	c.remove(o)
	check(c.segment_clear(Vector2.ZERO, Vector2(0, -10), 1.0), "removed")


func test_fast_sweep_does_not_tunnel_a_thin_wall() -> void:
	var c := CollisionWorld.new()
	c.add_box(Vector2(0, -9), Vector2(3, 0.05), 0.3, 2.0)
	check(not c.sweep_circle(Vector2.ZERO, Vector2(0, -17), 0.1, 1.0).is_empty(), "caught in one long step")


func test_sweep_starting_inside_hits_at_once() -> void:
	var c := CollisionWorld.new()
	c.add_circle(Vector2.ZERO, 1.0, 2.0)
	near(c.sweep_circle(Vector2(0.2, 0), Vector2(5, 0), 0.3, 1.0)["t"], 0.0, 0.0001, "t")
