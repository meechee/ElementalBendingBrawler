extends TestCase
## The drawn water, wind and flame that is wound round a fighter or thrown
## off a blow: it goes right round them, lets go when it should, and cleans
## up after itself.


## Turn the effects' clock on by `ticks`, `each` called on every one.
func _run(fx: Node, ticks: int, each: Callable = Callable()) -> int:
	for t: int in ticks:
		if fx.is_queued_for_deletion():
			return t
		Stepped.tick_override += 1
		if each.is_valid():
			each.call()
		fx._process(0.0)
	return ticks


## The box round every body it draws, in its own space.
func _room(fx: Node3D) -> AABB:
	var box := AABB()
	for part: Node in fx.get_children():
		var mi := part as MeshInstance3D
		if mi != null and mi.visible and mi.custom_aabb.has_volume():
			box = mi.custom_aabb if not box.has_volume() else box.merge(mi.custom_aabb)
	return box


func test_what_is_wound_round_a_fighter_lets_go_at_the_blow() -> void:
	Stepped.tick_override = 200
	for trade: StringName in [&"air", &"water"]:
		var w: SimWorld = make_world()
		var f: Fighter = add_fighter(w, trade, Vector2.ZERO, -1, Vector2(0, -1))
		script_of(f).tap(InputRecord.HEAVY)
		step(w)
		var coil: FxCoil = FxCoil.round_of(f)
		add_child(coil)
		check(coil.wet == (trade == &"water"), "%s: made of their own element" % trade)
		var wound: int = 0
		var widest := AABB()
		while f.current != null and f.current.phase() == 0 and wound < 60:
			step(w)
			Stepped.tick_override += 1
			coil._process(0.0)
			wound += 1
			widest = _room(coil) if _room(coil).size.x > widest.size.x else widest
		check(wound > 6 and not coil.is_queued_for_deletion(), "%s: there for the whole wind-up (%d ticks)" % [trade, wound])
		check(widest.position.x < -0.6 and widest.end.x > 0.6 and widest.position.z < -0.6 and widest.end.z > 0.6, "%s: right round them, %s" % [trade, widest])
		var left: int = _run(coil, 60, func() -> void: step(w))
		check(left <= int(FxCoil.LETS_GO) * Sim.POSE_TICKS + 6, "%s: gone %d ticks after the blow" % [trade, left])
		coil.free()
	Stepped.tick_override = -1


func test_a_guard_of_water_or_wind_is_as_big_as_the_fighter_and_can_be_seen_through() -> void:
	Stepped.tick_override = 200
	for guard: Node3D in [FxWaterGuard.new(), FxWindGuard.new()]:
		add_child(guard)
		_run(guard, 20)
		var box: AABB = _room(guard)
		check(box.size.x > 1.7 and box.size.y > 1.2, "%s is %s" % [guard.get_script().get_global_name(), box.size])
		for part: Node in guard.get_children():
			var m: ShaderMaterial = (part as MeshInstance3D).material_override as ShaderMaterial
			var path: PackedVector4Array = m.get_shader_parameter(&"path")
			for at: Vector4 in path:
				check(at.w < 0.24, "no part of it is a wall: %.2f thick" % at.w)
		guard.call(&"leave")
		check(_run(guard, 40) < 30, "and goes when it is dropped")
		guard.free()
	Stepped.tick_override = -1


func test_what_a_blow_throws_off_stays_near_it_and_goes() -> void:
	Stepped.tick_override = 200
	for fx: DrawnFx in [FxSplash.make(1.0, 3), FxSplash.make(0.8, 9, Vector3.FORWARD, false), FxFlecks.make(Vector3.FORWARD, 9, 1.0, 5)]:
		add_child(fx)
		var box: AABB = _room(fx)
		for i: int in 14:
			_run(fx, 3)
			if fx.is_queued_for_deletion():
				break
			box = box.merge(_room(fx))
		check(fx.is_queued_for_deletion(), "it is gone within three quarters of a second")
		check(box.is_finite() and box.size.length() < 6.0 and box.size.length() > 0.8, "it takes up %s" % box.size)
		fx.free()
	Stepped.tick_override = -1


func test_a_trail_is_spread_evenly_however_it_was_walked() -> void:
	# Standing still at both ends and quick in between.
	var path := PackedVector3Array([Vector3.ZERO, Vector3(0.01, 0, 0), Vector3(0.02, 0, 0), Vector3(1.5, 0, 0), Vector3(1.5, 0, 1.4), Vector3(1.5, 0, 1.41)])
	var out: PackedVector3Array = WindFx.even(path)
	eq(out.size(), path.size(), "as many points")
	near(out[0].distance_to(path[0]) + out[-1].distance_to(path[-1]), 0.0, 0.001, "the same ends")
	for i: int in range(1, out.size()):
		check(out[i].distance_to(out[i - 1]) > 0.35, "none bunched up (%.2f)" % out[i].distance_to(out[i - 1]))


func test_the_limb_that_strikes_is_the_one_that_burns() -> void:
	Stepped.tick_override = 200
	# The button, the tick of the move that is looked at, and the limb.
	for look: Array in [[InputRecord.HEAVY, &"foot_r"], [InputRecord.LIGHT, &"hand_l"]]:
		var w: SimWorld = make_world()
		var f: Fighter = add_fighter(w, &"fire", Vector2.ZERO, -1, Vector2(0, -1))
		var rig := FighterRig.new()
		rig.bind(f)
		script_of(f).tap(look[0])
		step(w)
		var trail: FxHandTrail = FxHandTrail.behind(f)
		if trail == null:
			check(false, "an Emberwright's blow has a flame")
			continue
		add_child(trail)
		var most: Dictionary[StringName, float] = {}
		while f.current != null and f.current.phase() < 2:
			step(w)
			Stepped.tick_override += 1
			rig.advance()
			rig._process(0.0)
			trail._process(0.0)
			if f.current != null and f.current.phase() == 1:
				for i: int in trail.bones.size():
					most[trail.bones[i]] = maxf(most.get(trail.bones[i], 0.0), trail.burns(i))
		for bone: StringName in most:
			if bone == look[1]:
				check(most[bone] > 0.8, "%s burns in full: %.2f" % [bone, most[bone]])
			elif look[0] == InputRecord.HEAVY:
				check(most[bone] <= FxHandTrail.PILOT + 0.01, "%s only keeps a pilot light: %.2f" % [bone, most[bone]])
		trail.free()
	Stepped.tick_override = -1


func test_a_trail_dries_into_the_hand_and_never_hangs_behind() -> void:
	Stepped.tick_override = 200
	var w: SimWorld = make_world()
	var f: Fighter = add_fighter(w, &"water", Vector2.ZERO, -1, Vector2(0, -1))
	var rig := FighterRig.new()
	rig.bind(f)
	f.focus = Fighter.MAX_FOCUS
	script_of(f).tap(InputRecord.SIGNATURE)
	step(w)
	var trail: FxHandTrail = FxHandTrail.behind(f)
	add_child(trail)
	var longest: float = 0.0
	var drying: int = 0
	while not trail.is_queued_for_deletion() and drying < 40:
		step(w)
		Stepped.tick_override += 1
		rig.advance()
		rig._process(0.0)
		trail._process(0.0)
		if trail.is_queued_for_deletion():
			break
		if trail._over >= 0:
			drying += 1
			check(trail._shows <= longest, "it only gets shorter")
			for i: int in trail.bones.size():
				check(trail._paths[i].points(trail._shows, 5)[-1].distance_to(rig.point(trail.bones[i])) < 0.01, "and still ends at the hand")
		longest = trail._shows
	check(drying > 3, "it was seen drying (%d ticks)" % drying)
	check(longest <= 4.0, "down to next to nothing (%.1f)" % longest)
	trail.free()
	Stepped.tick_override = -1


func test_feet_throw_up_spray_on_wet_ground_and_dust_on_dry() -> void:
	var w: SimWorld = make_world()
	w.ground._add(Ground.Kind.WET, Vector2(4, 0), 1.5, 600, 0)
	var made: Array[Node3D] = []
	for x: float in [0.0, 4.0]:
		var at := Vector3(x, 0, 0)
		made = [FloorFx.puff(w, at, 1.0, 3), FloorFx.blown(w, at, Vector3.RIGHT, 1.0, 3), FloorFx.ring(w, at, 1.0)]
		for fx: Node3D in made:
			check((fx is FxSplash) == (x == 4.0), "%s at %d m" % [fx.get_script().get_global_name(), int(x)])
			add_child(fx)
		near(made[2].position.x, x, 0.001, "the ring lies where they landed")
	near((made[1] as FxSplash).size, FloorFx.SPRAY * FloorFx.BESIDE, 0.001, "two on one beat in one place are not twice as much water")
	var viewed: Node3D = FloorFx.puff(null, Vector3.ZERO, 1.0, 3)
	check(viewed is FxDust, "in the move viewer there is no floor to be wet")
	viewed.free()


## What is large comes in over a few frames and goes out over a few: nothing is
## there at full size on its first frame, or taken away while it still shows.
func test_wind_opens_and_thins_out() -> void:
	var w: SimWorld = make_world()
	var f: Fighter = add_fighter(w, &"air", Vector2.ZERO)
	Stepped.tick_override = 50
	var guard := FxWindGuard.new()
	f.add_child(guard)
	var coil: FxCoil = FxCoil.round_of(f, 0.46)
	coil.stays = true
	w.add_child(coil)
	var sizes: Dictionary[String, Array] = {"guard": [], "coil": []}
	for i: int in 16:
		Stepped.tick_override = 50 + i
		guard._draw()
		coil._draw()
		sizes["guard"].append(guard._arcs[0].material_override.get_shader_parameter(&"path_long"))
		sizes["coil"].append(coil._bands[0].material_override.get_shader_parameter(&"path_long"))
	for what: String in sizes:
		var grew: Array = sizes[what]
		check(grew[0] < grew[15] * 0.45, "%s: %.2f m at first, %.2f m in the end" % [what, grew[0], grew[15]])
		check(grew[3] > grew[15] * 0.35, "and soon there: %.2f m after three ticks" % grew[3])
	var shot: Projectile = Projectile.launch(f, f.moves[Sim.SLOT_LIGHT].data, Vector2.ZERO, Vector2(0, -1))
	shot.ticks_left = 1
	step(w)
	check(not w.entities.has(shot) and not shot.is_queued_for_deletion(), "at the end of its reach it is only drawn")
	var worn: float = 0.0
	var speed: float = INF
	for i: int in Projectile.THINS_OUT - 1:
		var was: Vector3 = shot.position
		step(w)
		var now: float = (shot.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).material_override.get_shader_parameter(&"wear")
		check(now > worn and shot.position.distance_to(was) < speed, "thinner and slower")
		worn = now
		speed = shot.position.distance_to(was)
	check(worn > 0.8, "nearly nothing by the last tick (%.2f)" % worn)
	step(w)
	check(shot.is_queued_for_deletion(), "and gone")
	Stepped.tick_override = -1
	w.free()
