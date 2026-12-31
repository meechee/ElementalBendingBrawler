extends RefCounted
## The picture tools draw into a window of a size they choose, whatever the
## player's display choice is. The size comes from --window=<W>x<H> after
## `--`, 1920x1080 without it. Godot's own --resolution is no use here: the
## project opens fullscreen, and the engine ignores --resolution then.

const DEFAULT := Vector2i(1920, 1080)


## Put the tool's window up and wait until it is that size. Returns the size
## it ended up, which a small screen can make smaller than asked.
static func open(tree: SceneTree, args: PackedStringArray) -> Vector2i:
	if DisplayServer.get_name() == "headless":
		return Vector2i.ZERO
	var size: Vector2i = DisplaySettings.window_from_arguments(args)
	if size == Vector2i.ZERO:
		size = DEFAULT
	DisplaySettings.apply_window(tree.root, size)
	for i: int in 60:
		await tree.process_frame
		if DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_WINDOWED \
				and DisplayServer.window_get_size() == size:
			break
	var got: Vector2i = DisplayServer.window_get_size()
	print("TOOL_WINDOW %dx%d%s" % [got.x, got.y,
		"" if got == size else " (asked for %dx%d)" % [size.x, size.y]])
	return got
