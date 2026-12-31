extends TestCase
## The screens round a duel, worked without a display: title, settings,
## pause, result and the ways between them.

const FILE: String = "user://test_menus.cfg"


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().process_frame


func _main() -> Node:
	GraphicsSettings.save_path = FILE
	var main: Node = (load("res://game/main.tscn") as PackedScene).instantiate()
	add_child(main)
	return main


func _done(main: Node) -> void:
	main.free()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	DirAccess.remove_absolute(FILE)
	GraphicsSettings.save_path = "user://settings.cfg"
	PlayerSettings.load_all()
	PlayerSettings.apply()


func _press(node: Node, line: String) -> void:
	for b: Node in node.find_children("*", "Button", true, false):
		if (b as StripButton) != null and (b as StripButton).text == line:
			(b as StripButton).pressed.emit()
			return
	check(false, "no button says '%s'" % line)


func test_title_pages_lead_to_a_duel() -> void:
	var main: Node = _main()
	await _frames(2)
	var title: TitleScreen = main._title
	eq(title.page(), &"main", "opens on the main page")
	_press(title, "Settings")
	eq(title.page(), &"settings", "settings")
	title.show_page(&"main")
	_press(title, "Fight")
	eq(title.page(), &"level", "asks who to fight")
	_press(title, "Hard")
	await _frames(2)
	check(main._title == null and main._scene != null, "the fight replaces the title")
	var bot: InputSource = main._scene.world.fighters[1].input_source
	check(bot is DuelistBot and (bot as DuelistBot).level == DuelistBot.Level.HARD, "against the hard bot")
	check(main._scene.world.fighters[0].input_source is LocalInputSource, "with you in the first seat")
	check(main._scene.hud is DuelHud and (main._scene.hud as DuelHud).mark != null, "and a mark for your aim")
	check(not main._scene.camera.lock, "free to look about")
	_done(main)


func test_you_choose_both_trades_and_they_are_kept() -> void:
	var main: Node = _main()
	await _frames(2)
	var title: TitleScreen = main._title
	eq(title.mine.choices[title.mine.index], "Earth", "you begin as earth")
	eq(title.theirs.choices[title.theirs.index], "Anyone", "against whoever turns up")
	title.mine.select(3)
	title.theirs.select(1)
	_press(title, "Normal")
	await _frames(2)
	var there: Array = main._scene.world.fighters.map(func(f: Fighter) -> StringName: return f.element.id)
	eq(there, [ElementRegistry.ids()[3], ElementRegistry.ids()[1]], "those two fight")
	main.show_title(&"level")
	await _frames(2)
	eq(main._title.mine.index, 3, "and it is remembered")
	main._title.theirs.select(4)
	main.start_duel(1)
	var chance: StringName = main._scene.world.fighters[1].element.id
	for i: int in 4:
		main.start_duel(1, true)
		eq(main._scene.world.fighters[1].element.id, chance, "fighting again is against the same one")
	_done(main)


func test_pause_stops_everything_and_lets_go_again() -> void:
	var main: Node = _main()
	main.start_duel(0)
	await _frames(3)
	main._open_pause()
	check(get_tree().paused, "paused")
	var tick: int = main._scene.world.tick
	await _frames(5)
	eq(main._scene.world.tick, tick, "nobody moves")
	_press(main._pause, "Keep fighting")
	check(not get_tree().paused, "running again")
	await _frames(3)
	main._open_pause()
	_press(main._pause, "Leave the fight")
	await _frames(2)
	check(not get_tree().paused, "never left frozen")
	check(main._title != null and main._scene == null, "back at the title")
	_done(main)


func test_a_finished_duel_shows_the_result_and_starts_again() -> void:
	var main: Node = _main()
	main.start_duel(2)
	await _frames(2)
	var brawl: BrawlMatch = main._scene.brawl
	brawl.match_winner = main._scene.world.fighters[1].team
	brawl.wins[brawl.match_winner] = 3
	main._on_finished()
	await _frames(1)
	check(main._result != null, "the result is up")
	var labels: Array = main._result.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text)
	check(labels.has("YOU LOSE") and labels.has("0 to 3 against the Master"), "it says what happened: %s" % [labels])
	_press(main._result, "Fight again")
	check(main._result != null, "a button mashed from the fight does nothing yet")
	main._result._age = DuelResult.DEAF
	_press(main._result, "Fight again")
	await _frames(2)
	check(main._result == null and main._scene != null, "a new duel")
	eq(main._duel_level, 2, "at the same level")
	_done(main)


func test_player_settings_are_kept_and_applied() -> void:
	GraphicsSettings.save_path = FILE
	PlayerSettings.put(&"volume", 0.5)
	PlayerSettings.put(&"look_speed", 99.0)
	PlayerSettings.put(&"invert", 1.0)
	PlayerSettings._values.clear()
	near(PlayerSettings.value(&"volume"), 0.5, 0.001, "kept")
	near(PlayerSettings.value(&"look_speed"), 2.5, 0.001, "held inside its range")
	near(db_to_linear(AudioServer.get_bus_volume_db(0)), 0.5, 0.01, "and heard")
	PlayerSettings.put(&"music", 0.0)
	check(AudioServer.is_bus_mute(PlayerSettings.bus_index(&"Music")), "nothing is silence")
	var cfg := ConfigFile.new()
	cfg.set_value("player", "volume", "loud")
	cfg.save(FILE)
	PlayerSettings.load_all()
	near(PlayerSettings.value(&"volume"), 0.8, 0.001, "nonsense in the file falls back to the default")
	DirAccess.remove_absolute(FILE)
	GraphicsSettings.save_path = "user://settings.cfg"
	PlayerSettings.load_all()
	PlayerSettings.apply()


func test_settings_panel_changes_them() -> void:
	GraphicsSettings.save_path = FILE
	PlayerSettings.load_all()
	var panel := SettingsPanel.new()
	add_child(panel)
	var rows: Array[Node] = panel.get_children().filter(func(n: Node) -> bool: return n is ChoiceRow)
	eq(rows.size(), 9, "graphics, display, three volumes, two for the camera, vibration, look up and down")
	(rows[-1] as ChoiceRow).select(1)
	near(PlayerSettings.value(&"invert"), 1.0, 0.001, "looking up and down turned over")
	panel.free()
	DirAccess.remove_absolute(FILE)
	GraphicsSettings.save_path = "user://settings.cfg"
	PlayerSettings.load_all()
	PlayerSettings.apply()


func test_a_torn_strip_can_be_drawn_at_every_size_it_opens_and_shuts_through() -> void:
	var bad: PackedStringArray = []
	for words: String in ["FIGHT", "KNOCKOUT", "ROUND 1", "LAST ROUND", "ONE ROUND", "TIME"]:
		for wide: float in [40.0, 90.0, 300.0, 700.0]:
			for tall: float in [1.0, 1.5, 2.5, 4.0, 6.0, 9.0, 20.0, 74.0]:
				var around: PackedVector2Array = UiKit.torn_outline(Vector2(960, 80), wide, tall, hash(words))
				if Geometry2D.triangulate_polygon(around).is_empty():
					bad.append("%s %d x %.1f" % [words, wide, tall])
	eq(Array(bad), [], "no strip whose sides cross")
