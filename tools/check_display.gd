extends SceneTree
## Starts the real entry scene and reports how the window ended up, so the
## display choice is checked on the path a player takes: the engine opening
## the window, then the game's start-up. A unit test cannot do this, because
## the engine opens the window before any script runs.
##
##   godot --path . [engine switches] -s tools/check_display.gd -- [save=<id> | legacy=<id>] [game arguments]
##
## save=<id>    remember a choice as the menu would, and quit
## legacy=<id>  write only settings.cfg, as the build before window.cfg did, and quit
## otherwise    start the game and print
##   DISPLAY_RESULT decision=<..> opened=<mode> settled=<mode> size=WxH screen=WxH
## `opened` is how the engine opened the window, before the game's start-up
## ran; `settled` is what the system reports a few frames after it. Run it
## through tools/check_display.sh or .ps1: they point the game at a scratch
## settings folder, so the player's own choice is safe.

const NAMES: Dictionary[int, String] = {
	Window.MODE_WINDOWED: "windowed",
	Window.MODE_MINIMIZED: "minimized",
	Window.MODE_MAXIMIZED: "maximized",
	Window.MODE_FULLSCREEN: "fullscreen",
	Window.MODE_EXCLUSIVE_FULLSCREEN: "exclusive",
}


func _initialize() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("save="):
			DisplaySettings.save_choice(StringName(a.trim_prefix("save=")))
			print("DISPLAY_SAVED ", a.trim_prefix("save="))
			quit(0)
			return
		if a.begins_with("legacy="):
			var cfg := ConfigFile.new()
			cfg.set_value("display", "mode", a.trim_prefix("legacy="))
			cfg.save(DisplaySettings.save_path)
			print("DISPLAY_SAVED legacy ", a.trim_prefix("legacy="))
			quit(0)
			return
	var opened: int = DisplayServer.window_get_mode()
	# Only the window is under test. Drawing the title's arena would have a
	# software renderer preparing shaders for half a minute at each launch.
	root.disable_3d = true
	var main: Node = (load("res://game/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	for i: int in 12:
		await process_frame
	var settled: int = DisplayServer.window_get_mode()
	# Read once everything has settled: right after start-up the window still
	# has the size the project file gives it.
	var size: Vector2i = DisplayServer.window_get_size()
	var screen: Vector2i = DisplayServer.screen_get_size(DisplayServer.window_get_current_screen())
	print("DISPLAY_RESULT decision=%s opened=%s settled=%s size=%dx%d screen=%dx%d" % [
		DisplaySettings.startup_decision.replace(" ", "+"), NAMES.get(opened, str(opened)),
		NAMES.get(settled, str(settled)), size.x, size.y, screen.x, screen.y])
	@warning_ignore("unsafe_method_access")
	main.leave()
