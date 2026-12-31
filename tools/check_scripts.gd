extends SceneTree
## Loads every script, shader and resource in the project and fails loudly if
## any does not compile or load. Godot will happily start with a broken
## script and exit 0, so CI runs this first.
##
##   godot --headless --path . -s tools/check_scripts.gd
##
## Two rules keep this from hanging:
## - It never reloads a script that is already loaded. Reloading the script
##   that is running swaps its code out from under it, which on Windows broke
##   the lines after the loop so quit() was never reached.
## - If _initialize stops early for any reason, _process still ends the run.

var _finished: bool = false


func _initialize() -> void:
	var self_path: String = (get_script() as Script).resource_path
	var bad: PackedStringArray = PackedStringArray()
	var count: int = 0
	for path: String in _walk("res://"):
		var ext: String = path.get_extension()
		if ext not in ["gd", "gdshader", "tres", "tscn"]:
			continue
		count += 1
		if path == self_path:
			# Running proves it compiled.
			continue
		# Scripts go through the normal cache: each is compiled once, and one
		# that is already in use is left alone. Everything else is read fresh.
		var mode: ResourceLoader.CacheMode = ResourceLoader.CACHE_MODE_REUSE if ext == "gd" \
			else ResourceLoader.CACHE_MODE_IGNORE
		var res: Resource = ResourceLoader.load(path, "", mode)
		if res == null:
			bad.append(path)
		elif res is GDScript and not (res as GDScript).can_instantiate():
			bad.append(path)
	for p: String in bad:
		print("CHECK FAILED: ", p)
	print("CHECK_RESULT files=", count, " failed=", bad.size())
	_finished = true
	quit(1 if not bad.is_empty() or count == 0 else 0)


func _process(_delta: float) -> bool:
	if not _finished:
		print("CHECK FAILED: tools/check_scripts.gd stopped before it finished")
		print("CHECK_RESULT files=0 failed=1")
		quit(1)
	return false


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
