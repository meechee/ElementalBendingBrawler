extends TestCase
## The card between the menu and the fight, and what is got ready behind it.


func _cfg(mine: StringName, theirs: StringName) -> MatchConfig:
	var cfg: MatchConfig = MatchConfig.duel(mine, theirs)
	cfg.combatants[0].display_name = "You"
	cfg.combatants[1].display_name = "Journeyman"
	SeatLooks.dress(cfg)
	return cfg


func test_the_card_shows_both_fighters_of_every_pairing() -> void:
	for mine: StringName in ElementRegistry.ids():
		for theirs: StringName in ElementRegistry.ids():
			var card: VersusCard = VersusCard.make(_cfg(mine, theirs))
			add_child(card)
			var figures: Array[Node] = card.find_children("*", "SubViewport", false, false)
			eq(figures.size(), 2, "%s against %s: two fighters" % [mine, theirs])
			eq([card.left.id, card.right.id], [mine, theirs], "you on the left")
			for figure: Node in figures:
				check(figure.find_children("*", "Skeleton3D", true, false).size() == 1, "each with a body")
			card.free()


func test_the_card_for_more_than_two_has_no_halves() -> void:
	var card: VersusCard = VersusCard.make(MatchConfig.free_for_all([&"earth", &"water", &"air", &"fire"], &"bot"))
	add_child(card)
	check(card.left == null and card.right == null, "nobody is singled out")
	card.free()


func test_every_tip_fits_on_the_screen() -> void:
	for tip: String in VersusCard.TIPS:
		var wide: float = UiKit.body_font().get_string_size(tip, HORIZONTAL_ALIGNMENT_LEFT, -1, 38).x
		check(wide < 1300.0, "'%s' is %d wide of 1440 on the narrowest screen" % [tip, wide])


func test_nobody_moves_until_the_card_is_gone() -> void:
	var scene := MatchScene.new()
	add_child(scene)
	eq(scene.start(_cfg(&"earth", &"fire"), GraphicsSettings.tier(&"low")).size(), 0, "starts")
	scene.card_seconds = 0.5
	scene.raise_curtain()
	for i: int in 20:
		await get_tree().process_frame
	check(scene.is_loading(), "the card is up")
	eq(scene.world.tick, 0, "and the match waits for it")
	var click := InputEventMouseButton.new()
	click.pressed = true
	scene._input(click)
	eq(scene.card_seconds, 0.0, "a click asks for it to go")
	var waited: int = 0
	while scene.is_loading() and waited < 400:
		await get_tree().process_frame
		waited += 1
	check(not scene.is_loading(), "it goes")
	check(scene.brawl.auto_step and scene.world.tick > 0, "and the match runs")
	scene.free()


func test_a_fight_cuts_no_shape_that_was_not_ready() -> void:
	# The first of a kind takes milliseconds, and a hit asks for six at once.
	BrushStock.fill()
	for pair: Array in [[&"earth", &"water"], [&"fire", &"earth"]]:
		var before: int = BrushStock.cut_so_far()
		var cfg: MatchConfig = _cfg(pair[0], pair[1])
		cfg.seed_value = 77
		for k: int in 2:
			cfg.combatants[k].input_source = DuelistBot.new(500 + k, DuelistBot.Level.NORMAL)
		var scene := MatchScene.new()
		add_child(scene)
		eq(scene.start(cfg, GraphicsSettings.tier(&"low"), false, false).size(), 0, "starts")
		for i: int in 900:
			await get_tree().process_frame
		check(scene.world.tick > 800, "%s against %s fought" % pair)
		var late: int = BrushStock.cut_so_far() - before
		check(late <= 2, "%d shapes were cut during the fight; run tools/stock_brushes.gd again" % late)
		scene.free()


func test_a_ring_of_pillars_comes_up_over_several_frames() -> void:
	var root := Node3D.new()
	add_child(root)
	var def: ElementDef = ElementRegistry.get_element(&"earth")
	var ring := FxQuarryRing.new()
	ring.element = def
	ring.data = def.moves[&"signature"]
	ring.radius = 6.0
	for i: int in 9:
		ring.spots.append(Vector2.from_angle(TAU * i / 9.0) * 6.0)
	root.add_child(ring)
	var first: int = root.get_child_count() - 1
	check(first >= 1 and first <= FxQuarryRing.AT_ONCE, "%d of 9 in the first frame" % first)
	if first > 0:
		near((root.get_child(1) as Node3D).position.x, 6.0, 0.01, "the one in front leads")
	for i: int in 7:
		await get_tree().process_frame
	eq(root.get_child_count() - 1, 9, "all of them an eighth of a second later")
	root.free()


func test_the_skipping_stone_has_no_corners() -> void:
	var def: ElementDef = ElementRegistry.get_element(&"water")
	var move: MoveData = def.moves[&"ranged"]
	var disc: Node3D = move.effect.new()
	disc.call(&"setup", def, move)
	var body: MeshInstance3D = disc.get_child(0)
	var out: float = 0.0
	var at: PackedVector3Array = body.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	for i: int in at.size() - 1:
		# Along the rim, how far a straight edge cuts inside the circle.
		if absf(at[i].y) < 0.001 and absf(at[i + 1].y) < 0.001:
			out = maxf(out, 1.0 - ((at[i] + at[i + 1]) * 0.5).length() / move.radius)
	check(out > 0.0 and out < 0.002, "a straight edge cuts %.4f of the radius off" % out)
	disc.free()
