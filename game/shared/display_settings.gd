class_name DisplaySettings
extends RefCounted
## How the game window sits on the screen, and remembering the choice. The
## default is the whole screen at its own resolution.
##
## The engine opens the window before any script runs, so the choice is kept
## twice. settings.cfg holds the choice. window.cfg restates it as project
## settings, and project.godot names that file as its settings override, so
## the engine opens the window the chosen way first time and nothing has to
## switch once the game is up.
##
## Command line. Godot removes its own switches from OS.get_cmdline_args()
## before any script runs, and its --windowed does nothing at all in a
## running game (main.cpp: "if (init_windowed) { //do none.. }"). A game that
## opens fullscreen therefore cannot honour --windowed or --resolution. The
## game takes its own arguments after `--` instead:
##   --display=<fullscreen|exclusive|windowed>   for this run
##   --window=<W>x<H>                            a window of this size, this run
## The engine's --fullscreen and --maximized do act on the window; they are
## noticed and left alone. With a saved Window choice --resolution works too,
## because then the engine is opening a window anyway.

const DEFAULT: StringName = &"fullscreen"
## id, name in the menu
const MODES: Array[Array] = [
	[&"fullscreen", "Fullscreen (borderless)"],
	[&"exclusive", "Fullscreen (exclusive)"],
	[&"windowed", "Window"],
]
const WINDOW_SIZES: Array[Vector2i] = [
	Vector2i(2560, 1440), Vector2i(1920, 1080), Vector2i(1600, 900), Vector2i(1280, 720), Vector2i(960, 540),
]
const DISPLAY_ARGUMENT: String = "--display="
const WINDOW_ARGUMENT: String = "--window="
const MODE_SETTING: String = "display/window/size/mode"
const OVERRIDE_SETTING: String = "application/config/project_settings_override"
## Smallest window --window= accepts.
const SMALLEST := Vector2i(320, 180)

## Where the choice is kept. Variables so tests can use scratch files.
static var save_path: String = "user://settings.cfg"
## The copy the engine reads at start-up. Must be the file project.godot
## names in application/config/project_settings_override.
static var engine_path: String = "user://window.cfg"
## What apply_at_startup() decided, for the display check and for logs:
## "headless", "argument:window", "argument:<id>", "command_line",
## "saved:<id>" or "saved:<id> repaired".
static var startup_decision: String = ""


static func ids() -> Array[StringName]:
	var out: Array[StringName] = []
	for m: Array in MODES:
		out.append(m[0])
	return out


static func load_choice() -> StringName:
	var cfg := ConfigFile.new()
	var id: StringName = DEFAULT
	if cfg.load(save_path) == OK:
		id = StringName(str(cfg.get_value("display", "mode", DEFAULT)))
	return id if ids().has(id) else DEFAULT


## Remember a choice, and tell the engine to open the window that way next
## time. `screen` is the size of the screen the window is on; it sizes the
## window for the Window choice.
static func save_choice(id: StringName, screen: Vector2i = current_screen()) -> void:
	var cfg := ConfigFile.new()
	cfg.load(save_path)
	cfg.set_value("display", "mode", String(id))
	cfg.save(save_path)
	write_engine_file(id, screen)


## Restate a choice as the project settings the engine opens the window by.
static func write_engine_file(id: StringName, screen: Vector2i) -> void:
	var size := Vector2i.ZERO
	if window_mode(id) == Window.MODE_WINDOWED and screen.x > 0 and screen.y > 0:
		size = window_size(screen)
	var cfg := ConfigFile.new()
	cfg.set_value("display", "window/size/mode", int(window_mode(id)))
	cfg.set_value("display", "window/size/window_width_override", size.x)
	cfg.set_value("display", "window/size/window_height_override", size.y)
	cfg.save(engine_path)


## Size of the screen the game window is on, or zero without a display.
static func current_screen() -> Vector2i:
	if DisplayServer.get_name() == "headless":
		return Vector2i.ZERO
	return DisplayServer.screen_get_size(DisplayServer.window_get_current_screen())


## The mode the engine was asked to open the window in: project.godot's,
## or window.cfg's when there is one.
static func project_mode() -> int:
	return int(ProjectSettings.get_setting(MODE_SETTING, Window.MODE_WINDOWED))


## The choice named by a --display=<id> argument, or &"" when there is none.
static func from_arguments(user_args: PackedStringArray) -> StringName:
	for a: String in user_args:
		if a.begins_with(DISPLAY_ARGUMENT):
			var id := StringName(a.trim_prefix(DISPLAY_ARGUMENT))
			if ids().has(id):
				return id
	return &""


## The size named by a --window=<W>x<H> argument, or zero when there is none
## or it makes no sense.
static func window_from_arguments(user_args: PackedStringArray) -> Vector2i:
	for a: String in user_args:
		if a.begins_with(WINDOW_ARGUMENT):
			var parts: PackedStringArray = a.trim_prefix(WINDOW_ARGUMENT).to_lower().split("x")
			if parts.size() == 2 and parts[0].is_valid_int() and parts[1].is_valid_int():
				var size := Vector2i(int(parts[0]), int(parts[1]))
				if size.x >= SMALLEST.x and size.y >= SMALLEST.y:
					return size
	return Vector2i.ZERO


## The window mode for a choice.
static func window_mode(id: StringName) -> Window.Mode:
	match id:
		&"exclusive":
			return Window.MODE_EXCLUSIVE_FULLSCREEN
		&"windowed":
			return Window.MODE_WINDOWED
	return Window.MODE_FULLSCREEN


## Size for the windowed choice: the largest 16:9 size from WINDOW_SIZES
## that fits the screen with room for the title bar and taskbar.
static func window_size(screen: Vector2i) -> Vector2i:
	for size: Vector2i in WINDOW_SIZES:
		if size.x <= screen.x * 0.92 and size.y <= screen.y * 0.88:
			return size
	return WINDOW_SIZES[-1]


static func apply(id: StringName, window: Window) -> void:
	if window == null or DisplayServer.get_name() == "headless":
		return
	var mode: Window.Mode = window_mode(id)
	if mode == Window.MODE_WINDOWED:
		apply_window(window, window_size(DisplayServer.screen_get_size(window.current_screen)))
	else:
		window.mode = mode


## A window of exactly this size, in the middle of its screen.
static func apply_window(window: Window, size: Vector2i) -> void:
	if window == null or DisplayServer.get_name() == "headless":
		return
	window.mode = Window.MODE_WINDOWED
	var screen: int = window.current_screen
	window.size = size
	window.position = DisplayServer.screen_get_position(screen) + (DisplayServer.screen_get_size(screen) - size) / 2


## Settle the window at start-up. The engine has already opened it by
## window.cfg, so usually there is nothing to do. In order: this run's own
## arguments, then an engine switch that changed the window, then a saved
## choice the engine did not know about (a settings file from an older
## build, or a deleted window.cfg), which is applied and written out.
static func apply_at_startup(window: Window,
		user_args: PackedStringArray = OS.get_cmdline_user_args()) -> void:
	if window == null or DisplayServer.get_name() == "headless":
		startup_decision = "headless"
		return
	var size: Vector2i = window_from_arguments(user_args)
	if size != Vector2i.ZERO:
		startup_decision = "argument:window"
		apply_window(window, size)
		return
	var asked: StringName = from_arguments(user_args)
	if asked != &"":
		startup_decision = "argument:%s" % asked
		apply(asked, window)
		return
	if DisplayServer.window_get_mode() != project_mode():
		# --fullscreen or --maximized, or the editor holding the game in
		# its own panel.
		startup_decision = "command_line"
		return
	var saved: StringName = load_choice()
	startup_decision = "saved:%s" % saved
	if int(window_mode(saved)) != project_mode():
		startup_decision += " repaired"
		apply(saved, window)
		write_engine_file(saved, current_screen())
