extends TestCase
## What is shown round a duel's fighting: staged shots, the tally, rubble,
## light and the lens. The pictures themselves are looked at, not tested.


func _duel_scene() -> MatchScene:
	var cfg: MatchConfig = bot_config([&"earth", &"earth"], 3)
	cfg.warmup_ticks = 5
	cfg.first_warmup_ticks = DuelDirector.INTRO_TICKS
	var scene := MatchScene.new()
	scene.follow_seat = 0
	add_child(scene)
	eq(Array(scene.start(cfg)), [], "the duel starts")
	return scene


func test_the_introduction_can_be_skipped() -> void:
	var scene: MatchScene = _duel_scene()
	eq(scene.director.shot, DuelDirector.Shot.INTRO, "it opens on the two of them")
	check(scene.director.face != null, "looking at one of them")
	scene.director.skip_intro()
	for i: int in 30:
		await get_tree().physics_frame
	eq(scene.director.shot, DuelDirector.Shot.NONE, "gone")
	scene.free()


func test_a_knockout_slows_time_and_gives_it_back() -> void:
	var scene: MatchScene = _duel_scene()
	scene.director.skip_intro()
	for i: int in 70:
		await get_tree().physics_frame
	var usual: int = Sim.TICK_RATE
	eq(Engine.physics_ticks_per_second, usual, "full speed in the fight")
	var hit := HitInfo.new()
	hit.source = 0
	hit.damage = 1000.0
	hit.direction = Vector2(1, 0)
	hit.knockback = 10.0
	hit.hit_pause = 8
	var falls: Fighter = scene.world.fighters[1]
	falls.receive_hit(hit)
	await get_tree().process_frame
	eq(scene.director.shot, DuelDirector.Shot.KNOCKOUT, "the last blow is staged")
	eq(Engine.physics_ticks_per_second, usual, "the blow itself snaps")
	var hung: int = 0
	while falls.hit_pause > 0 and hung < 60:
		await get_tree().process_frame
		hung += 1
	var from: Vector2 = falls.pos2()
	check(hung < 20, "the pause of the hit is over as soon as after any other: %d frames" % hung)
	await get_tree().process_frame
	await get_tree().process_frame
	check(Engine.physics_ticks_per_second < usual, "the flight is slow")
	check(falls.pos2().distance_to(from) < 1.0, "and is all still to come")
	scene.free()
	eq(Engine.physics_ticks_per_second, usual, "leaving in the middle of it leaves nothing slow")


func test_the_last_blow_is_seen_land_and_then_it_is_a_cut() -> void:
	var scene: MatchScene = _duel_scene()
	scene.director.skip_intro()
	for i: int in 70:
		await get_tree().physics_frame
	var cam: FollowCamera = scene.camera
	var before: Vector3 = -cam.global_basis.z
	var hit := HitInfo.new()
	hit.source = 0
	hit.damage = 1000.0
	hit.direction = Vector2(1, 0)
	scene.world.fighters[1].receive_hit(hit)
	var turns := PackedFloat32Array()
	for i: int in 40:
		await get_tree().process_frame
		var now: Vector3 = -cam.global_basis.z
		turns.append(rad_to_deg(before.angle_to(now)))
		before = now
	var jumps: int = 0
	for t: float in turns:
		if t > 20.0:
			jumps += 1
		else:
			check(t < 6.0, "never a whip round: %.1f degrees in a frame" % t)
	eq(jumps, 1, "one cut")
	check(turns[0] < 6.0, "the blow lands in the player's own view")
	eq(cam.stage, 1.0, "then it is the shot from the side")
	scene.free()


func test_a_knockout_keeps_the_one_thrown_high_in_the_picture() -> void:
	var scene: MatchScene = _duel_scene()
	scene.director.skip_intro()
	for i: int in 70:
		await get_tree().physics_frame
	var director: DuelDirector = scene.director
	var up: Fighter = scene.world.fighters[1]
	var stays: Fighter = scene.world.fighters[0]
	for high: float in [0.0, 1.5, 4.0]:
		up.pos = Vector3(stays.pos.x + 3.0, high, stays.pos.z)
		up.vel = Vector3.ZERO
		director._subject = up
		director._other = stays
		scene.camera.stage_pair.assign([up, stays])
		director._frame_knockout()
		scene.camera.stage = 1.0
		scene.camera._place(1.0)
		for f: Fighter in [up, stays]:
			var head: Vector3 = scene.camera.frame_point(f.pos + Vector3(0, 1.75, 0), 16.0 / 9.0)
			var foot: Vector3 = scene.camera.frame_point(f.pos, 16.0 / 9.0)
			# The strip that calls it ends 386 of 1080 down.
			check(head.z > 0.0 and absf(head.x) < 0.95 and head.y < 1.0 - 2.0 * 386.0 / 1080.0,
				"%.1f m up: the head of %s is under the words, at %s" % [high, f.display_name, head])
			check(foot.y > -1.0, "%.1f m up: and the feet are in the picture, at %.2f" % [high, foot.y])
	scene.free()


## Eleven metres apart, from the side both were specks at the picture's edges.
func test_a_knockout_from_far_away_is_seen_from_beside_the_one_who_falls() -> void:
	var scene: MatchScene = _duel_scene()
	scene.director.skip_intro()
	for i: int in 70:
		await get_tree().physics_frame
	var director: DuelDirector = scene.director
	var falls: Fighter = scene.world.fighters[1]
	var stands: Fighter = scene.world.fighters[0]
	stands.pos = Vector3(-14.0, 0, -5.0)
	falls.pos = Vector3(-5.0, 0, -13.0)
	falls.knock = (falls.pos2() - stands.pos2()).normalized() * 10.0
	director._subject = falls
	director._other = stands
	var rest: Vector2 = director._comes_to_rest(falls)
	near(rest.distance_to(falls.pos2()), 2.0, 0.1, "it is known where the slide will end")
	director._frame_knockout()
	falls.pos = Vector3(rest.x, 0, rest.y)
	falls.knock = Vector2.ZERO
	director._hold_both(1.0)
	var eye := Vector2(scene.camera.stage_eye.x, scene.camera.stage_eye.z)
	check(eye.distance_to(rest) > 2.0 and eye.distance_to(rest) < 4.5, "a few steps from where they lie: %.1f m" % eye.distance_to(rest))
	check(eye.distance_to(stands.pos2()) > 11.0, "and beyond them, seen from the winner")
	scene.camera.stage_pair.assign([falls, stands])
	scene.camera.stage = 1.0
	scene.camera._place(1.0)
	for f: Fighter in [falls, stands]:
		var middle: Vector3 = scene.camera.frame_point(f.pos + Vector3(0, 0.8, 0), 16.0 / 9.0)
		check(middle.z > 0.0 and absf(middle.x) < 0.9 and absf(middle.y) < 0.95, "%s is in the picture, at %s" % [f.display_name, middle])
	scene.free()


func test_hits_in_a_row_are_counted_until_they_are_answered() -> void:
	var call := SideCall.new()
	add_child(call)
	for i: int in 3:
		call.landed(5.0)
		call._process(0.3)
	eq(call.blows, 3, "three quick ones are one row")
	near(call.took, 15.0, 0.001, "with what they took")
	call._process(SideCall.ROW)
	call.landed(8.0)
	eq(call.blows, 1, "one that comes late starts again")
	call.landed(8.0)
	call.broken()
	call.landed(3.0)
	eq(call.blows, 1, "and so does one after being hit back")
	check(SideCall.there(0.0) <= 0.001 and SideCall.there(SideCall.STAYS * 0.5) >= 0.999 \
		and SideCall.there(SideCall.STAYS + SideCall.GOES) <= 0.001, "it comes in, stays and goes")
	call.free()


func test_tally_counts_both_sides() -> void:
	var w: SimWorld = make_world()
	var tally := DuelTally.new()
	tally.watch(w)
	w.emit_event(CombatEvent.Type.HIT, 0, 1, 12.0)
	w.emit_event(CombatEvent.Type.HIT, 0, 1, 4.0, Vector3.ZERO, &"slam")
	w.emit_event(CombatEvent.Type.HIT, 1, 0, 9.0)
	w.emit_event(CombatEvent.Type.PERFECT_GUARD, 0, 1)
	var rows: Array[PackedStringArray] = tally.rows(0)
	eq(rows[0], PackedStringArray(["Damage dealt", "16", "9"]), "damage")
	eq(rows[1], PackedStringArray(["Hardest blow", "12", "9"]), "hardest")
	eq(rows[2], PackedStringArray(["Perfect guards", "0", "1"]), "guards")
	eq(rows[3], PackedStringArray(["Thrown into stone", "1", "0"]), "thrown")
	eq(tally.rows(1)[0], PackedStringArray(["Damage dealt", "9", "16"]), "and from the other side")


func test_rubble_never_piles_up() -> void:
	var w: SimWorld = make_world()
	var field := RubbleField.new()
	add_child(field)
	field.attach(w)
	for i: int in 12:
		w.fire_cue(&"cover_rubble", Vector3(i % 4 - 2.0, 0, 1), &"earth")
	eq(field.pieces(), RubbleField.MOST, "the oldest go first")
	w.emit_event(CombatEvent.Type.ROUND_STARTED)
	eq(field.pieces(), 0, "swept between rounds")


func test_blast_lights_are_few_and_off_on_low() -> void:
	var before: GraphicsTier = GraphicsSettings.current
	GraphicsSettings.current = GraphicsSettings.tier(&"high")
	var lit: Array[BlastLight] = []
	for i: int in 6:
		lit.append(BlastLight.make(Vector3.ZERO, Color.GREEN, 1.0))
		add_child(lit[-1])
	eq(lit.filter(func(l: BlastLight) -> bool: return not l.is_queued_for_deletion()).size(), BlastLight.MOST, "at most three")
	GraphicsSettings.current = GraphicsSettings.tier(&"low")
	eq(BlastLight.make(Vector3.ZERO, Color.GREEN, 1.0), null, "none on low")
	GraphicsSettings.current = before


func test_the_lens_widens_only_against_stone() -> void:
	near(FollowCamera.lens(3.5), FollowCamera.FOV, 0.001, "room to stand back")
	near(FollowCamera.lens(0.3), FollowCamera.WIDE_FOV, 0.001, "none")
	check(FollowCamera.lens(1.5) > FollowCamera.lens(2.0), "and evenly in between")


func test_the_buttons_say_what_can_be_done_now() -> void:
	var scene: MatchScene = _duel_scene()
	var who: Fighter = scene.world.fighters[0]
	var list := MoveList.new()
	add_child(list)
	list.fill(who, Hud.control_entries(who, false), false)
	eq(list.rows.size(), 6, "six buttons")
	who.breath = Fighter.MAX_BREATH
	who.focus = 0.0
	check(list.can(Sim.SLOT_RANGED), "breath for the special")
	check(not list.can(Sim.SLOT_SIGNATURE), "no focus for the signature")
	who.focus = Fighter.MAX_FOCUS
	check(list.can(Sim.SLOT_SIGNATURE), "and now there is")
	who.breath = 0.0
	check(not list.can(Sim.SLOT_RANGED), "no breath left")
	check(list.can(Sim.SLOT_LIGHT), "a light is free")
	list.free()
	scene.free()


func test_a_refused_press_never_looks_like_a_hit() -> void:
	for id: StringName in ElementRegistry.ids():
		var left: Node3D = VfxDirector.fizzle(id, 3)
		check(left is FxDust or left is FxSplash, "%s: what fizzles out is not a star" % id)
		left.free()
