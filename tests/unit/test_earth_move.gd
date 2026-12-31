extends TestCase


func _setup(enemy_at: Vector2 = Vector2(0, -9)) -> Array:
	var w: SimWorld = make_world()
	var a: Fighter = add_fighter(w, &"earth", Vector2.ZERO)
	var b: Fighter = add_fighter(w, &"fire", enemy_at, -1, Vector2(0, 1))
	script_of(a).held.aim = enemy_at.normalized()
	return [w, a, b]


func _raised(w: SimWorld) -> Array[Cover]:
	var out: Array[Cover] = []
	for c: Cover in w.covers():
		if c.kind == Cover.Kind.RAISED:
			out.append(c)
	return out


func test_first_press_raises_a_rock_in_front() -> void:
	var s: Array = _setup()
	var w: SimWorld = s[0]
	var move: MoveData = (s[1] as Fighter).element.moves[Sim.SLOT_RANGED]
	script_of(s[1]).tap(InputRecord.RANGED)
	step(w, move.startup)
	eq(_raised(w).size(), 0, "not before the stamp lands")
	step(w, 2)
	var rocks: Array[Cover] = _raised(w)
	eq(rocks.size(), 1, "one rock")
	near(rocks[0].obstacle.center.y, -float(move.params["raise_distance"]), 0.01, "in front of the fighter")
	near(rocks[0].obstacle.center.x, 0.0, 0.01, "on the facing line")
	eq((s[2] as Fighter).health, Fighter.MAX_HEALTH, "raising hurts nobody")
	near((s[1] as Fighter).breath, Fighter.MAX_BREATH - move.breath_cost, 0.4, "raising costs breath")


func test_raised_rock_is_real_cover() -> void:
	var s: Array = _setup(Vector2(0, -9))
	var w: SimWorld = s[0]
	script_of(s[1]).tap(InputRecord.RANGED)
	step(w, 30)
	script_of(s[2]).tap(InputRecord.RANGED)
	step(w, 120)
	eq((s[1] as Fighter).health, Fighter.MAX_HEALTH, "the rock stopped the fire volley")
	var blocked: Vector2 = w.collision.move_circle(Vector2(0, -0.6), Vector2(0, -2), Fighter.RADIUS, 0.0)
	check(blocked.y > -1.6 or absf(blocked.x) > 0.3, "it blocks walking too")


func test_second_press_sends_it() -> void:
	var s: Array = _setup()
	var w: SimWorld = s[0]
	var a: Fighter = s[1]
	var b: Fighter = s[2]
	var move: MoveData = a.element.moves[Sim.SLOT_RANGED]
	script_of(a).tap(InputRecord.RANGED)
	step(w, 40)
	var breath: float = a.breath
	script_of(a).tap(InputRecord.RANGED)
	step(w, 4)
	check(a.breath >= breath, "sending is free")
	step(w, 80)
	near(b.health, Fighter.MAX_HEALTH - move.damage, 0.001, "the rock hit for full damage")
	eq(_raised(w).size(), 0, "the rock left its place")
	var hit: CombatEvent = events_of(w, CombatEvent.Type.HIT)[0]
	eq(hit.move_id, &"earth_stomp_and_send", "move id")
	eq(hit.element_id, &"earth", "element")


func test_sent_rock_is_stopped_by_cover() -> void:
	var s: Array = _setup()
	var w: SimWorld = s[0]
	w.collision.add_circle(Vector2(0, -5.5), 0.75, 4.0)
	script_of(s[1]).tap(InputRecord.RANGED)
	step(w, 40)
	script_of(s[1]).tap(InputRecord.RANGED)
	step(w, 100)
	eq((s[2] as Fighter).health, Fighter.MAX_HEALTH, "pillar in the way")


func test_rock_can_be_aimed_after_raising() -> void:
	var s: Array = _setup(Vector2(7, -1.6))
	var w: SimWorld = s[0]
	script_of(s[1]).held.aim = Vector2(0, -1)
	script_of(s[1]).tap(InputRecord.RANGED)
	step(w, 40)
	var rock: Cover = _raised(w)[0]
	script_of(s[1]).held.aim = ((s[2] as Fighter).pos2() - rock.obstacle.center).normalized()
	script_of(s[1]).tap(InputRecord.RANGED)
	step(w, 100)
	check((s[2] as Fighter).health < Fighter.MAX_HEALTH, "turned and sent it sideways")


func test_a_rock_off_to_the_side_flies_at_whoever_is_faced() -> void:
	# The Stonewright has walked away from the line between rock and target.
	# Sent along the facing, the rock would pass the target by three metres.
	var w: SimWorld = make_world()
	var a: Fighter = add_fighter(w, &"earth", Vector2(3, 0))
	var b: Fighter = add_fighter(w, &"fire", Vector2(3, -9))
	script_of(a).tap(InputRecord.RANGED)
	step(w, 45)
	eq(_raised(w).size(), 1, "a rock stands")
	a.set_pos2(Vector2(0, 0))
	script_of(a).held.aim = (b.pos2() - a.pos2()).normalized()
	script_of(a).tap(InputRecord.RANGED)
	step(w, 90)
	check(b.health < Fighter.MAX_HEALTH, "it still hits")


func test_a_rock_is_not_steered_at_someone_steam_hides() -> void:
	var w: SimWorld = make_world()
	var a: Fighter = add_fighter(w, &"earth", Vector2(3, 0))
	var b: Fighter = add_fighter(w, &"fire", Vector2(3, -9))
	script_of(a).tap(InputRecord.RANGED)
	step(w, 45)
	a.set_pos2(Vector2(-1, 0))
	w.ground._add(Ground.Kind.STEAM, b.pos2(), 3.0, 600, -1)
	script_of(a).held.aim = (b.pos2() - a.pos2()).normalized()
	script_of(a).tap(InputRecord.RANGED)
	step(w, 12)
	var shots: Array = w.entities.filter(func(e: SimEntity) -> bool: return e is Projectile)
	eq(shots.size(), 1, "sent")
	if shots.size() == 1:
		var straight_at: Vector2 = (b.pos2() - Vector2(shots[0].pos.x, shots[0].pos.z)).normalized()
		check(rad_to_deg(absf(straight_at.angle_to(shots[0].dir))) > 1.0, "but not at the hidden fighter")


func test_unsent_rock_crumbles() -> void:
	var s: Array = _setup()
	var w: SimWorld = s[0]
	var life: int = w.ground.rules.stone_ticks
	script_of(s[1]).tap(InputRecord.RANGED)
	step(w, 20)
	var obstacle_count: int = w.collision.obstacles.size()
	eq(obstacle_count, 1, "rock is in the collision world")
	step(w, life - 10)
	eq(_raised(w).size(), 1, "still standing just before its time")
	step(w, 20)
	eq(_raised(w).size(), 0, "crumbled when its time was up")
	eq(w.collision.obstacles.size(), 0, "and left the collision world")
	check(not events_of(w, CombatEvent.Type.COVER_CHANGED).is_empty(), "cover change event")


func test_shots_break_a_raised_rock() -> void:
	var s: Array = _setup(Vector2(0, -7))
	var w: SimWorld = s[0]
	script_of(s[1]).tap(InputRecord.RANGED)
	step(w, 25)
	var rock: Cover = _raised(w)[0]
	for i: int in 3:
		script_of(s[2]).tap(InputRecord.RANGED)
		step(w, 60)
		(s[2] as Fighter).breath = Fighter.MAX_BREATH
	check(rock.durability < rock.max_durability or not rock.alive, "fire wore the rock down")


func test_sends_a_nearby_arena_boulder_when_it_has_no_rock() -> void:
	var w: SimWorld = make_world()
	var arena := Arena.new()
	add_child(arena)
	arena.build(w, false)
	var boulder: Cover = arena.add_round_cover(Cover.Kind.BOULDER, Vector2(0, -2.2), 0.95, 1.8, 40.0, 20.0, 1800)
	var a: Fighter = add_fighter(w, &"earth", Vector2.ZERO)
	var b: Fighter = add_fighter(w, &"fire", Vector2(0, -10))
	script_of(a).held.aim = Vector2(0, -1)
	script_of(a).tap(InputRecord.RANGED)
	step(w, 100)
	check(not boulder.is_solid(), "the boulder was taken")
	near(b.health, Fighter.MAX_HEALTH - a.element.moves[Sim.SLOT_RANGED].damage, 0.001, "and thrown")
	eq(a.breath, Fighter.MAX_BREATH, "for free")


## A boulder is bigger than what flies. It starts as it stood, as big and as
## hot, and leaves its shell behind. (The rock that was raised for it is in
## test_sent_stone.gd.)
func test_a_boulder_flies_out_of_its_shell() -> void:
	for hot: bool in [false, true]:
		var s: Array = _setup()
		var w: SimWorld = s[0]
		var boulder: Cover = Cover.spawn_raised(w, Vector2(0, -1.8), 0.9, 1.8, 40.0, 6000, 1)
		var drawn := MeshInstance3D.new()
		drawn.name = "Whole"
		if hot:
			drawn.material_overlay = ShaderMaterial.new()
		boulder.add_child(drawn)
		Stepped.tick_override = 100
		script_of(s[1]).tap(InputRecord.RANGED)
		var stone: Node3D = null
		for i: int in 40:
			step(w)
			for n: Node in w.get_children():
				if n is Projectile:
					stone = n.get_child(0)
			if stone != null:
				break
		check(stone != null, "it is sent")
		var body: Node3D = stone.get(&"_body")
		stone.call(&"_process", 0.0)
		near(body.global_position.y, 0.9, 0.03, "its middle is where it was")
		near(body.global_basis.get_scale().x * float(stone.get(&"_radius")), 0.9, 0.03, "as big as it was")
		var glows: bool = (body.find_children("*", "MeshInstance3D", true, false) + [body]).any(
			func(n: Node) -> bool: return n is MeshInstance3D and (n as MeshInstance3D).material_overlay != null)
		eq(glows, hot, "it glows on if it glowed")
		check(w.get_children().any(func(n: Node) -> bool: return n is FxShatter), "the shell stays behind")
		Stepped.tick_override = 100 + 12
		stone.call(&"_process", 0.0)
		near(body.global_position.y, Fighter.CHEST, 0.03, "it has climbed to where it flies")
		near(body.global_basis.get_scale().x, 1.0, 0.02, "and is its own size")
		Stepped.tick_override = -1
		w.free()


func test_raised_earth_is_capped() -> void:
	# Three for each fighter: their own oldest goes. Eight in the arena: the
	# oldest of all goes.
	var w: SimWorld = make_world()
	var rules: GroundRules = w.ground.rules
	var stones: Array[Cover] = []
	for i: int in rules.stones_per_fighter + 1:
		w.tick += 1
		stones.append(Cover.spawn_raised(w, Vector2(-8 + i * 1.5, 0), 0.5, 1.3, 30.0, 6000, 1))
	step(w)
	eq(_raised(w).size(), rules.stones_per_fighter, "three for one fighter")
	check(not stones[0].alive, "their own oldest went")
	for i: int in 6:
		w.tick += 1
		Cover.spawn_raised(w, Vector2(-8 + i * 1.5, 4), 0.5, 1.3, 30.0, 6000, 2 + i / 2)
	step(w)
	eq(_raised(w).size(), rules.stones_in_arena, "eight in the arena")
	check(not stones[1].alive, "the oldest of all went")


func test_no_room_no_rock() -> void:
	var w: SimWorld = make_world()
	var a: Fighter = add_fighter(w, &"earth", Vector2(0, -17.4))
	script_of(a).held.aim = Vector2(0, -1)
	script_of(a).tap(InputRecord.RANGED)
	step(w, 40)
	eq(_raised(w).size(), 0, "no rock outside the arena")
	eq(a.status, Fighter.Status.FREE, "and the fighter is not stuck")


func test_a_real_blow_during_the_stamp_cancels_it() -> void:
	var s: Array = _setup(Vector2(0, -1.6))
	script_of(s[1]).tap(InputRecord.RANGED)
	step(s[0], 6)
	var hit := HitInfo.new()
	hit.damage = 14.0
	(s[1] as Fighter).receive_hit(hit)
	step(s[0], 60)
	eq(_raised(s[0]).size(), 0, "interrupted before the rock came up")
