extends TestCase
## Smoke tests of the real scenes, run without a display. They prove the
## game boots, the menu builds a valid match and a match runs with its
## camera, rigs and HUD. They cannot prove anything about how it looks.

func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _six_bots() -> MatchConfig:
	var cfg: MatchConfig = MatchConfig.free_for_all(
		[&"earth", &"water", &"air", &"fire", &"earth", &"fire"], &"bot")
	cfg.warmup_ticks = 10
	return cfg


func test_main_scene_boots_to_the_menu() -> void:
	var packed: PackedScene = load("res://game/main.tscn")
	check(packed != null, "main scene loads")
	var main: Node = packed.instantiate()
	add_child(main)
	await _frames(2)
	var titles: Array[Node] = main.get_children().filter(func(n: Node) -> bool: return n is TitleScreen)
	eq(titles.size(), 1, "the title screen is showing")
	eq(ProjectSettings.get_setting("application/config/name"), GameInfo.TITLE, "window title matches the game title")
	eq(ProjectSettings.get_setting("application/run/main_scene"), "res://game/main.tscn", "main scene setting")


func test_menu_defaults_to_one_player_against_a_bot() -> void:
	var menu := SetupMenu.new()
	add_child(menu)
	var cfg: MatchConfig = menu.build_config()
	eq(cfg.combatants.size(), 2, "two seats filled")
	eq(cfg.combatants[0].controller, &"keyboard", "seat 1")
	eq(cfg.combatants[1].controller, &"bot", "seat 2")
	eq(Array(menu.problems()), [], "ready to start")


func test_menu_catches_bad_seat_choices() -> void:
	var menu := SetupMenu.new()
	add_child(menu)
	menu.set_seat(1, 1, 0)
	check("share" in " ".join(menu.problems()), "two seats on one keyboard is flagged")
	menu.set_seat(0, 0, 0)
	menu.set_seat(1, 0, 0)
	check(not menu.problems().is_empty(), "an empty table cannot start")
	for i: int in 6:
		menu.set_seat(i, 6, i % 4)
	eq(Array(menu.problems()), [], "six bots is fine")
	eq(menu.build_config().combatants.size(), 6, "six seats")
	eq(menu.build_config().combatants[3].element_id, &"fire", "element choice is kept")


func test_menu_start_hands_over_a_valid_config() -> void:
	var menu := SetupMenu.new()
	add_child(menu)
	var got: Array[MatchConfig] = []
	menu.start_requested.connect(func(cfg: MatchConfig) -> void: got.append(cfg))
	menu.set_seat(0, 0, 0)
	menu.set_seat(1, 0, 0)
	(menu.find_child("Start", true, false) as Button).pressed.emit()
	eq(got.size(), 0, "start is refused while there are problems")
	menu.set_seat(0, 6, 0)
	menu.set_seat(1, 6, 3)
	(menu.find_child("Start", true, false) as Button).pressed.emit()
	eq(got.size(), 1, "start goes through once it is valid")
	if got.size() == 1:
		eq(Array(got[0].validate()), [], "and the config is valid")


func test_six_bot_match_runs_on_its_own() -> void:
	var scene := MatchScene.new()
	add_child(scene)
	eq(Array(scene.start(_six_bots(), GraphicsSettings.tier(&"low"))), [], "starts")
	await _frames(240)
	check(scene.world.tick >= 200, "the match steps itself every physics frame, tick %d" % scene.world.tick)
	eq(scene.brawl.phase, BrawlMatch.Phase.FIGHT, "countdown gave way to the fight")
	check(scene.camera is OverviewCamera, "no local player: shared camera")
	check(scene.hud != null and scene.vfx != null, "HUD and effects are attached")
	for f: Fighter in scene.world.fighters:
		check(f.get_children().any(func(n: Node) -> bool: return n is FighterVisual), "fighter %d has a rig" % f.slot)
	var moved: int = 0
	for f: Fighter in scene.world.fighters:
		if f.pos2().distance_to(scene.arena.spawn_points(6)[f.slot]["position"]) > 0.5:
			moved += 1
	check(moved >= 4, "bots are moving, %d of 6" % moved)


func test_one_local_player_gets_the_follow_camera() -> void:
	var cfg := MatchConfig.new()
	cfg.combatants.append(CombatantConfig.make(&"earth", &"gamepad", 0, "P1"))
	cfg.combatants.append(CombatantConfig.make(&"fire", &"bot", 1, "Bot"))
	var scene := MatchScene.new()
	add_child(scene)
	eq(Array(scene.start(cfg, GraphicsSettings.tier(&"medium"))), [], "starts")
	await _frames(5)
	check(scene.camera is FollowCamera, "third-person camera")
	check(cfg.combatants[0].input_source is LocalInputSource, "seat 1 reads a device")
	check(cfg.combatants[1].input_source is SparringBot, "seat 2 is a bot")
	eq((cfg.combatants[0].input_source as LocalInputSource).camera, scene.camera, "stick directions follow the camera")
	var cam_pos: Vector3 = scene.camera.global_position
	var room: CollisionWorld = scene.world.collision
	check(Vector2(cam_pos.x, cam_pos.z).length() < room.arena_radius + room.camera_room, "the camera is no further out than the arena has room for it")


func test_two_local_players_share_the_overview() -> void:
	var cfg := MatchConfig.new()
	cfg.combatants.append(CombatantConfig.make(&"air", &"gamepad", 0, "P1"))
	cfg.combatants.append(CombatantConfig.make(&"water", &"gamepad", 1, "P2"))
	cfg.combatants[1].device = 1
	var scene := MatchScene.new()
	add_child(scene)
	eq(Array(scene.start(cfg, GraphicsSettings.tier(&"medium"))), [], "starts")
	check(scene.camera is OverviewCamera, "shared camera")
	eq((cfg.combatants[1].input_source as LocalInputSource).aim_mode, LocalInputSource.AimMode.POINTER, "stick aim")


func test_match_scene_refuses_a_bad_config() -> void:
	var scene := MatchScene.new()
	add_child(scene)
	check(not scene.start(MatchConfig.free_for_all([&"earth"])).is_empty(), "one fighter is refused")
	eq(scene.world, null, "nothing was built")


func test_graphics_tier_is_applied_to_the_viewport() -> void:
	var vp: Viewport = get_viewport()
	GraphicsSettings.apply(GraphicsSettings.tier(&"low"), vp)
	eq(vp.msaa_3d, Viewport.MSAA_DISABLED, "low: no MSAA")
	eq(vp.screen_space_aa, Viewport.SCREEN_SPACE_AA_FXAA, "low: post-process AA")
	near(vp.scaling_3d_scale, 0.75, 0.0001, "low: 75% render scale")
	GraphicsSettings.apply(GraphicsSettings.tier(&"ultra"), vp)
	eq(vp.msaa_3d, Viewport.MSAA_8X, "ultra: 8x MSAA")
	near(vp.scaling_3d_scale, 1.0, 0.0001, "ultra: native")
	eq(GraphicsSettings.current.id, &"ultra", "current tier is recorded for other lanes")


func test_every_move_pose_is_drawn_by_the_placeholder_rig() -> void:
	for id: StringName in ElementRegistry.ids():
		for move: MoveData in ElementRegistry.get_element(id).moves.values():
			check(Mannequin.POSES.has(move.pose), "%s uses pose '%s' which the rig does not know" % [move.id, move.pose])
	check(Mannequin.POSES.has(&"send"), "the second half of Stomp and Send")


func test_rig_follows_the_fighters_state() -> void:
	var w: SimWorld = make_world()
	var f: Fighter = add_fighter(w, &"earth", Vector2.ZERO)
	var rig := Mannequin.new()
	rig.bind(f)
	eq(rig.pose_family(), &"idle", "idle")
	script_of(f).held.move = Vector2(1, 0)
	step(w, 3)
	eq(rig.pose_family(), &"walk", "walk")
	script_of(f).held.move = Vector2.ZERO
	script_of(f).tap(InputRecord.RANGED)
	step(w, 3)
	eq(rig.pose_family(), &"stomp", "stomp")
	eq(rig.pose_phase(), 0, "gather")
	step(w, 14)
	eq(rig.pose_phase(), 1, "strike")
	step(w, 30)
	script_of(f).tap(InputRecord.RANGED)
	step(w, 3)
	eq(rig.pose_family(), &"send", "send")
	step(w, 40)
	script_of(f).held.buttons = InputRecord.GUARD
	step(w, 2)
	eq(rig.pose_family(), &"guard", "guard")
	var hit := HitInfo.new()
	hit.damage = 500.0
	hit.breaks_guard = true
	f.receive_hit(hit)
	eq(rig.pose_family(), &"ko", "knocked out")


func test_display_choice_defaults_to_fullscreen_and_respects_the_command_line() -> void:
	eq(DisplaySettings.DEFAULT, &"fullscreen", "fullscreen unless told otherwise")
	eq(DisplaySettings.window_mode(&"fullscreen"), Window.MODE_FULLSCREEN, "borderless fullscreen at the screen's own size")
	eq(DisplaySettings.window_mode(&"exclusive"), Window.MODE_EXCLUSIVE_FULLSCREEN, "exclusive")
	eq(DisplaySettings.window_mode(&"windowed"), Window.MODE_WINDOWED, "window")
	eq(DisplaySettings.window_mode(&"nonsense"), Window.MODE_FULLSCREEN, "unknown falls back to fullscreen")
	# The engine opens the window itself, before any script runs: in the
	# default choice's mode, or as window.cfg says. Launching the real game
	# is checked by tools/check_display.sh, which needs a display.
	# Read from the file itself: on a machine where a Window choice is saved,
	# ProjectSettings already holds that choice instead.
	var project := ConfigFile.new()
	eq(project.load("res://project.godot"), OK, "project.godot can be read")
	eq(project.get_value("display", "window/size/mode", -1), int(DisplaySettings.window_mode(DisplaySettings.DEFAULT)),
		"the project file opens the window in the default choice's mode")
	eq(project.get_value("application", "config/project_settings_override", ""), DisplaySettings.engine_path,
		"the project file reads the window file DisplaySettings writes")
	eq(DisplaySettings.from_arguments(PackedStringArray(["--demo", "--display=windowed"])), &"windowed", "--display names a choice")
	eq(DisplaySettings.from_arguments(PackedStringArray(["--display=sideways"])), &"", "an unknown choice is ignored")
	eq(DisplaySettings.from_arguments(PackedStringArray(["--demo"])), &"", "no argument, no choice")
	eq(DisplaySettings.window_from_arguments(PackedStringArray(["--window=1280x720"])), Vector2i(1280, 720), "--window names a size")
	eq(DisplaySettings.window_from_arguments(PackedStringArray(["--window=2560X1440", "--demo"])), Vector2i(2560, 1440), "a capital X is fine")
	for bad: String in ["--window=1280", "--window=0x0", "--window=axb", "--window=10x10", "--demo"]:
		eq(DisplaySettings.window_from_arguments(PackedStringArray([bad])), Vector2i.ZERO, "%s is not a size" % bad)
	eq(DisplaySettings.window_size(Vector2i(3440, 1440)), Vector2i(1920, 1080), "1080p window on a 1440-high ultrawide")
	eq(DisplaySettings.window_size(Vector2i(3840, 2160)), Vector2i(2560, 1440), "1440p window on a 4K screen")
	eq(DisplaySettings.window_size(Vector2i(1920, 1080)), Vector2i(1600, 900), "smaller window on a 1080p screen")
	var small: Vector2i = DisplaySettings.window_size(Vector2i(1366, 768))
	check(small.x <= 1366 and small.y <= 768 and small.x * 9 == small.y * 16, "fits a small laptop, still 16:9: %s" % small)


func test_a_saved_display_choice_is_written_for_the_engine_too() -> void:
	# The engine opens the window before any script runs, so the choice is
	# restated as project settings in the file project.godot reads.
	var keep: Array[String] = [DisplaySettings.save_path, DisplaySettings.engine_path]
	DisplaySettings.save_path = "user://test_display_settings.cfg"
	DisplaySettings.engine_path = "user://test_display_window.cfg"
	eq(DisplaySettings.load_choice(), DisplaySettings.DEFAULT, "nothing saved: the default")
	var want: Dictionary[StringName, Array] = {
		&"windowed": [Window.MODE_WINDOWED, 1920, 1080],
		&"exclusive": [Window.MODE_EXCLUSIVE_FULLSCREEN, 0, 0],
		&"fullscreen": [Window.MODE_FULLSCREEN, 0, 0],
	}
	for id: StringName in want:
		DisplaySettings.save_choice(id, Vector2i(3440, 1440))
		eq(DisplaySettings.load_choice(), id, "%s is remembered" % id)
		var cfg := ConfigFile.new()
		eq(cfg.load(DisplaySettings.engine_path), OK, "the engine's copy exists for %s" % id)
		eq(cfg.get_value("display", "window/size/mode", -1), int(want[id][0]), "%s: the mode the engine opens in" % id)
		eq(cfg.get_value("display", "window/size/window_width_override", -1), want[id][1], "%s: window width" % id)
		eq(cfg.get_value("display", "window/size/window_height_override", -1), want[id][2], "%s: window height" % id)
	# Saved with no screen to measure (no display): the engine's own window size.
	DisplaySettings.save_choice(&"windowed", Vector2i.ZERO)
	var bare := ConfigFile.new()
	bare.load(DisplaySettings.engine_path)
	eq(bare.get_value("display", "window/size/window_width_override", -1), 0, "no screen: no forced size")
	for path: String in [DisplaySettings.save_path, DisplaySettings.engine_path]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	DisplaySettings.save_path = keep[0]
	DisplaySettings.engine_path = keep[1]


func test_menu_offers_the_display_choice() -> void:
	var menu := SetupMenu.new()
	add_child(menu)
	var display: OptionButton = menu.find_child("Display", true, false) as OptionButton
	check(display != null, "the menu has a Display option")
	if display != null:
		eq(display.item_count, DisplaySettings.MODES.size(), "every mode is offered")
	menu.free()


func test_graphics_quality_is_remembered_as_soon_as_it_is_picked() -> void:
	var keep: String = GraphicsSettings.save_path
	GraphicsSettings.save_path = "user://test_graphics_settings.cfg"
	var menu := SetupMenu.new()
	add_child(menu)
	var graphics: OptionButton = menu.find_child("Graphics", true, false) as OptionButton
	check(graphics != null, "the menu has a Graphics option")
	if graphics != null:
		eq(graphics.item_count, 4, "all four levels are offered")
		graphics.select(3)
		graphics.item_selected.emit(3)
		eq(GraphicsSettings.load_choice().id, &"low", "remembered without starting a match")
		near(get_viewport().scaling_3d_scale, GraphicsSettings.tier(&"low").render_scale, 0.0001, "and in force at once")
	menu.free()
	var again := SetupMenu.new()
	add_child(again)
	eq(again.selected_tier().id, &"low", "the next menu opens on it")
	again.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GraphicsSettings.save_path))
	GraphicsSettings.save_path = keep


func test_one_local_player_sees_their_controls() -> void:
	var cfg: MatchConfig = MatchConfig.free_for_all([&"fire", &"water"], &"bot")
	cfg.combatants[0].controller = &"keyboard"
	var scene := MatchScene.new()
	add_child(scene)
	eq(scene.start(cfg, GraphicsSettings.tier(&"low")).size(), 0, "starts")
	var rows: Array[PackedStringArray] = scene.hud.controls_text()
	eq(rows.size(), 6, "six buttons on screen")
	if rows.size() == 6:
		eq(rows[0][1], "Bellows Combo", "left click is the Emberwright's light")
		eq(rows[1][1], "Kiln Door", "right click is the Emberwright's heavy")
	scene.free()


func test_loading_curtain_shows_every_effect_once_then_lifts() -> void:
	var cfg: MatchConfig = MatchConfig.free_for_all([&"earth", &"water", &"air", &"fire"], &"bot")
	var scene := MatchScene.new()
	add_child(scene)
	eq(scene.start(cfg, GraphicsSettings.tier(&"low")).size(), 0, "starts")
	check(not scene.is_loading(), "no curtain without a screen to draw on")
	scene.raise_curtain()
	check(scene.is_loading(), "curtain is up")
	var stage: Node3D = scene.vfx.get_node_or_null(^"Prewarm")
	check(stage != null, "the effects are staged")
	if stage != null:
		# Every move with a drawn effect, a burst per trade, two dust rings, the strokes of a hit,
		# the plain swing, from the floor three marks and a painted stone, and the stock of drawings
		# that are made in variants.
		var drawn: int = 0
		for id: StringName in ElementRegistry.ids():
			for move: MoveData in ElementRegistry.get_element(id).moves.values():
				if move.effect != null:
					drawn += 1
		check(drawn >= 12, "light, heavy and special of four trades have effects (%d)" % drawn)
		eq(stage.get_child_count(), drawn + 4 + 2 + 1 + 1 + 3 + 1 + 1, "all of them are on the stage")
		check(stage.get_node(^"Stock").get_child_count() > 40, "with every variant of what a fight draws most")
		check(stage.global_position.y < -2.0, "out of sight under the floor")
		# Stone in the camera's way turns glassy, and that is a drawing of its own to the renderer.
		var glassy: Dictionary[Material, bool] = {}
		for node: Node in stage.get_node(^"Stock").find_children("*", "MeshInstance3D", true, false):
			if (node as MeshInstance3D).transparency > 0.0:
				glassy[(node as MeshInstance3D).material_override] = true
		var shaders: Dictionary[Shader, bool] = {}
		for m: Material in glassy:
			shaders[(m as ShaderMaterial).shader] = true
		for cover: Node in scene.world.get_children():
			if cover is Cover:
				for node: Node in cover.find_children("*", "MeshInstance3D", true, false):
					var paint: ShaderMaterial = (node as MeshInstance3D).get_active_material(0) as ShaderMaterial
					check(paint == null or shaders.has(paint.shader), "%s has been seen glassy before the fight" % node.name)
	scene.card_seconds = 0.0
	BrushStock.fill()
	for i: int in MatchScene.CURTAIN_FRAMES + 60:
		await get_tree().process_frame
	check(not scene.is_loading(), "the curtain lifts")
	check(scene.vfx.get_node_or_null(^"Prewarm") == null, "and the stage is cleared away")
	scene.free()
