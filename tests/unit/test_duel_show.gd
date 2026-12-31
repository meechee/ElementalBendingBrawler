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
	scene.world.fighters[1].receive_hit(hit)
	await get_tree().process_frame
	eq(scene.director.shot, DuelDirector.Shot.KNOCKOUT, "the last blow is staged")
	check(Engine.physics_ticks_per_second < usual, "slowly")
	scene.free()
	eq(Engine.physics_ticks_per_second, usual, "leaving in the middle of it leaves nothing slow")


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
