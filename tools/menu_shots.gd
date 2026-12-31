extends SceneTree
## Pictures of every screen around a duel: title, opponents, settings, the
## aim mark free and locked, pause and result. They run the real main scene.
##
##   godot --path . --fixed-fps 60 -s tools/menu_shots.gd -- <out_dir> [only=<name>] [--window=<W>x<H>]

const ToolWindow := preload("res://tools/tool_window.gd")

var _out: String = "tests/visual/out"
var _only: String = ""
var _saved: int = 0


func _initialize() -> void:
	await process_frame
	var args: PackedStringArray = OS.get_cmdline_user_args()
	await ToolWindow.open(self, args)
	if args.size() > 0 and not args[0].begins_with("--"):
		_out = args[0]
	for a: String in args:
		if a.begins_with("only="):
			_only = a.trim_prefix("only=")
	DirAccess.make_dir_recursive_absolute(_out)
	GraphicsSettings.save_path = "user://menu_shots.cfg"
	RenderingServer.render_loop_enabled = false
	var main: Node = (load("res://game/main.tscn") as PackedScene).instantiate()
	root.disable_3d = true
	root.add_child(main)
	await _wait(4)
	for page: Array in [["title", &"main"], ["opponents", &"level"], ["settings", &"settings"]]:
		if _only in ["", page[0]]:
			main._title.show_page(page[1])
			await _shot(page[0])
	if _only in ["", "aim", "locked", "pause"]:
		main.start_duel(1)
		main._scene.director.skip_intro()
		await _wait(110)
		await _shot("aim")
		main._scene.camera.lock = true
		await _wait(20)
		await _shot("locked")
		main._open_pause()
		await _shot("pause")
		main._pause.resume()
		await _wait(2)
	if _only in ["", "result"]:
		var cfg: MatchConfig = main.duel_config(2)
		cfg.first_warmup_ticks = 0
		cfg.rounds_to_win = 1
		cfg.seed_value = 5
		main._start(cfg)
		main._duel_level = 2
		# A bot plays the player's side, and the display stays out of the way
		# so that nothing is drawn while they fight.
		main._scene.world.fighters[0].input_source = DuelistBot.new(9, DuelistBot.Level.HARD)
		main._scene.hud.visible = false
		var guard: int = 0
		while main._result == null and guard < 60 * 150:
			await process_frame
			guard += 1
		await _wait(50)
		main._scene.hud.visible = true
		await _shot("result")
	print("MENU_SHOTS_RESULT saved=%d" % _saved)
	DirAccess.remove_absolute("user://menu_shots.cfg")
	quit(0 if _saved > 0 else 1)


func _wait(frames: int) -> void:
	for i: int in frames:
		await process_frame


func _shot(what: String) -> void:
	if _only != "" and _only != what:
		return
	await _wait(12)
	root.disable_3d = false
	RenderingServer.render_loop_enabled = true
	await _wait(2)
	await RenderingServer.frame_post_draw
	if root.get_texture().get_image().save_png("%s/menu_%s.png" % [_out, what]) == OK:
		_saved += 1
	RenderingServer.render_loop_enabled = false
	root.disable_3d = true
