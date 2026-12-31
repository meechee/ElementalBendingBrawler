class_name DisplaySettings
extends RefCounted
## How the game window sits on the screen, and remembering the choice. The
## default is the whole screen at its own resolution.

const SAVE_PATH: String = "user://settings.cfg"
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
## Engine command-line switches that already say how the window should be.
## When one is given, the saved choice is left alone for that run.
const ENGINE_SWITCHES: PackedStringArray = [
	"--windowed", "-w", "--fullscreen", "-f", "--maximized", "-m", "--resolution", "--position", "--headless",
]


static func ids() -> Array[StringName]:
	var out: Array[StringName] = []
	for m: Array in MODES:
		out.append(m[0])
	return out


static func load_choice() -> StringName:
	var cfg := ConfigFile.new()
	var id: StringName = DEFAULT
	if cfg.load(SAVE_PATH) == OK:
		id = StringName(str(cfg.get_value("display", "mode", DEFAULT)))
	return id if ids().has(id) else DEFAULT


static func save_choice(id: StringName) -> void:
	var cfg := ConfigFile.new()
	cfg.load(SAVE_PATH)
	cfg.set_value("display", "mode", String(id))
	cfg.save(SAVE_PATH)


## True when the engine was started with its own window switches.
static func set_on_command_line(args: PackedStringArray = OS.get_cmdline_args()) -> bool:
	for a: String in args:
		if ENGINE_SWITCHES.has(a):
			return true
	return false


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
		window.mode = Window.MODE_WINDOWED
		var screen: int = window.current_screen
		var size: Vector2i = window_size(DisplayServer.screen_get_size(screen))
		window.size = size
		window.position = DisplayServer.screen_get_position(screen) + (DisplayServer.screen_get_size(screen) - size) / 2
	else:
		window.mode = mode


## Apply the saved choice at start-up, unless the command line already chose.
static func apply_saved(window: Window) -> void:
	if not set_on_command_line():
		apply(load_choice(), window)
