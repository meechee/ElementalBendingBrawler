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
