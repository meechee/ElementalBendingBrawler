extends SceneTree
## Loads every script, shader and resource in the project and fails loudly if
## any does not compile or load. Godot will happily start with a broken
## script and exit 0, so CI runs this first.
##
##   godot --headless --path . -s tools/check_scripts.gd


func _initialize() -> void:
	var bad: PackedStringArray = PackedStringArray()
	var count: int = 0
	for path: String in _walk("res://"):
		var ext: String = path.get_extension()
		if ext not in ["gd", "gdshader", "tres", "tscn"]:
			continue
		count += 1
		var res: Resource = ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE)
		if res == null:
			bad.append(path)
		elif res is GDScript and not (res as GDScript).can_instantiate():
			bad.append(path)
	for p: String in bad:
		print("CHECK FAILED: ", p)
	print("CHECK_RESULT files=%d failed=%d" % [count, bad.size()])
	quit(1 if not bad.is_empty() or count == 0 else 0)


func _walk(dir: String) -> PackedStringArray:
	var out := PackedStringArray()
	var d: DirAccess = DirAccess.open(dir)
	if d == null:
		return out
	for sub: String in d.get_directories():
		if sub.begins_with(".") or sub == "build":
			continue
		out.append_array(_walk(dir.path_join(sub)))
	for file: String in d.get_files():
		out.append(dir.path_join(file))
	return out
