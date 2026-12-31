extends TestCase
## The give in the camera and the clock the drawn effects keep: what can be
## held on to without looking at it.


func _between(value: float, least: float, most: float, what: String) -> void:
	check(value >= least and value <= most, "%s: %.3f is not within %.3f and %.3f" % [what, value, least, most])


func test_effects_follow_the_frame_on_show_and_last_as_long_as_before() -> void:
	Stepped.tick_override = 100
	var burst: ImpactBurst = ImpactBurst.make(Vector3.ZERO, 1.0, Color.WHITE, Color.GRAY)
	add_child(burst)
	var pictures: Dictionary[float, bool] = {}
	var lasted: int = 0
	# Three frames to a tick, as on a fast screen.
	for frame: int in 180:
		Stepped.tick_override = 100 + frame / 3
		Stepped.part_override = (frame % 3 + 1) / 3.0
		pictures[Stepped.age(100)] = true
		burst._process(0.0)
		if burst.is_queued_for_deletion():
			break
		lasted = Stepped.tick() - 99
	near(Stepped.age(100), (Stepped.moment() - 100.0) / Sim.POSE_TICKS, 0.001, "it is where the frame is")
	_between(lasted, ImpactBurst.GROW.size() * Sim.POSE_TICKS - 1, ImpactBurst.GROW.size() * Sim.POSE_TICKS + 3, "ticks a hit star lasts")
	check(pictures.size() >= (lasted - 1) * 3, "a new picture on every frame: %d in %d ticks" % [pictures.size(), lasted])
	Stepped.tick_override = 50
	check(Stepped.age(100) < 0.0, "and it knows when the clock was turned back")
	Stepped.tick_override = -1
	Stepped.part_override = 1.0
	burst.free()


func test_a_value_runs_through_its_drawings_without_a_corner() -> void:
	near(Stepped.along([1.0, 2.0, 4.0], 0.0), 1.0, 0.001, "on the first")
	near(Stepped.along([1.0, 2.0, 4.0], 1.0), 2.0, 0.001, "on the second")
	near(Stepped.along([1.0, 2.0, 4.0], 9.0), 4.0, 0.001, "and it stays on the last")
	var values: Array[float] = [-0.85, 0.10, -0.03, 0.0]
	var before: float = Stepped.along(values, 0.0)
	var pace: float = INF
	for i: int in range(1, 301):
		var at: float = i / 100.0
		var here: float = Stepped.along(values, at)
		var low: float = minf(values[int(at - 0.005)], values[int(at - 0.005) + 1])
		var high: float = maxf(values[int(at - 0.005)], values[int(at - 0.005) + 1])
		check(here >= low - 0.001 and here <= high + 0.001, "it goes no further than its drawings do, at %.2f" % at)
		if pace != INF:
			check(absf(here - before - pace) < 0.0015, "no corner at %.2f" % at)
		pace = here - before
		before = here


func test_a_trail_does_not_depend_on_the_frame_rate() -> void:
	# The same way walked at one frame a tick and at three; a quarter turn.
	var ways: Array[PackedVector3Array] = []
	for frames: int in [1, 3]:
		var way := Traced.new()
		for t: int in 24:
			Stepped.tick_override = 200 + t
			for f: int in frames:
				Stepped.part_override = float(f + 1) / frames
				var a: float = Stepped.moment() * 0.07
				way.mark(Vector3(cos(a), 0.0, sin(a)))
				way.keep(12.0)
		ways.append(way.points(12.0, 9))
		check(way.lasted() <= 14.0, "it forgets what is behind the trail: %.1f" % way.lasted())
	for i: int in 9:
		near(ways[0][i].distance_to(ways[1][i]), 0.0, 0.005, "point %d" % i)
	# A body the rules move is drawn between two ticks, and so is its trail.
	var put := Traced.new()
	for t: int in 3:
		Stepped.tick_override = 300 + t
		put.put(Vector3(t, 0, 0))
	Stepped.part_override = 0.25
	near(put.seen().x, 1.25, 0.001, "between the last tick and this one")
	Stepped.tick_override = -1
	Stepped.part_override = 1.0


func test_the_camera_shakes_without_jumping_and_comes_to_rest() -> void:
	var feel := CameraFeel.new()
	feel.shake(0.5)
	feel.knock(Vector3.RIGHT, 0.3)
	var before: Vector2 = feel.shift()
	var worst: float = 0.0
	var furthest: float = 0.0
	for i: int in 160:
		feel.step(1.0 / 160.0, 0.0, false, false)
		worst = maxf(worst, feel.shift().distance_to(before))
		before = feel.shift()
		furthest = maxf(furthest, feel.push.length())
	var alone := CameraFeel.new()
	alone.shake(0.6)
	var swing: float = 0.0
	var at: Vector2 = alone.shift()
	for i: int in 60:
		alone.step(1.0 / 60.0, 0.0, false, false)
		swing = maxf(swing, alone.shift().distance_to(at))
		at = alone.shift()
	_between(swing, 0.01, 0.075, "metres the hardest shake moves the picture in a frame at 60 a second")
	_between(furthest, 0.18, 0.42, "metres the eye is knocked")
	check(worst < 0.09, "the most the picture moves in one frame at 160 a second is %.3f m" % worst)
	check(feel.push.length() < 0.01, "back where it was a second later")
	near(feel.rattle, 0.0, 0.001, "and still")


func test_the_knock_is_the_same_at_any_frame_rate() -> void:
	var reached: Array[float] = []
	for rate: int in [30, 60, 160]:
		var feel := CameraFeel.new()
		feel.knock(Vector3.RIGHT, 0.3)
		var most: float = 0.0
		for i: int in rate:
			feel.step(1.0 / rate, 0.0, false, false)
			most = maxf(most, feel.push.length())
		reached.append(most)
	check(absf(reached[0] - reached[2]) < 0.06, "%.3f, %.3f and %.3f m" % reached)


func test_the_lens_opens_on_a_run_and_closes_for_a_signature() -> void:
	var feel := CameraFeel.new()
	for i: int in 60:
		feel.step(1.0 / 60.0, 1.0, false, false)
	near(feel.wider, CameraFeel.RUN_WIDER, 0.2, "degrees wider at a run")
	for i: int in 30:
		feel.step(1.0 / 60.0, 0.0, false, true)
	_between(feel.closer, 4.0, CameraFeel.GATHER_CLOSER, "degrees closer half a second into the gather")


func test_only_the_two_in_it_feel_a_blow_in_the_camera() -> void:
	var m: BrawlMatch = make_match(bot_config([&"earth", &"earth", &"earth"] as Array[StringName], 1))
	for seat: int in 3:
		var cam := FollowCamera.new()
		add_child(cam)
		cam.follow(m.world.fighters[seat], m.world)
		var vfx := VfxDirector.new()
		add_child(vfx)
		vfx.attach(m.world, cam)
		var e := CombatEvent.new()
		e.type = CombatEvent.Type.HIT
		e.source = 0
		e.target = 1
		e.amount = 14.0
		m.world.fighters[1].blow_dir = Vector2.RIGHT
		vfx._on_event(e)
		cam.feel.step(0.03, 0.0, false, false)
		eq(cam.feel.push.length() > 0.01, seat < 2, "seat %d" % seat)
		vfx.free()
		cam.free()


func test_running_into_a_wall_stops_the_run_and_the_legs() -> void:
	for way: Vector2 in [Vector2(0, -1), Vector2(0.6, -0.8)]:
		var w: SimWorld = make_world()
		var f: Fighter = add_fighter(w, &"earth", Vector2.ZERO)
		w.collision.add_box(Vector2(0, -3.0), Vector2(20.0, 0.4), 0.0, 1.2)
		script_of(f).held.move = way
		step(w, 40)
		near(f.vel.z, 0.0, 0.2, "%s: no speed left into the wall" % way)
		var along: float = absf(way.x) * f.walk_speed()
		check(absf(f.vel.x) >= along * 0.9, "%s: along it they still get on, at %.1f" % [way, absf(f.vel.x)])
		if way.x == 0.0:
			check(not f.is_running(), "nobody runs on the spot")
		var stood: float = f.pos.x
		script_of(f).held.move = Vector2(0, 1)
		step(w, 12)
		check(f.pos.z > -2.15 + 0.4, "%s: and away from it they are off at once (%.2f)" % [way, f.pos.z])
		near(f.pos.x, stood, 1.2, "without a slide")
		w.free()
