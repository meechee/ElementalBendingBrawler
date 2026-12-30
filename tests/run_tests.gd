extends SceneTree
## The project's own small test runner (no add-ons, so nothing to break on an
## engine update).
##
##   godot --headless --path . --fixed-fps 60 -s tests/run_tests.gd [-- filter] [-- --layers=unit,replay]
##
## Prints one line per test and ends with
##   TEST_RESULT run=<n> passed=<n> failed=<n> checks=<n>
## Use tools/run_tests.sh rather than this directly: it also checks that the
## number of tests that ran equals the number that exist, and scans the log
## for errors Godot does not turn into a non-zero exit code.

const LAYERS: Array[String] = ["unit", "replay", "sim", "net"]


func _initialize() -> void:
	await process_frame
	var filter: String = ""
	var layers: Array[String] = LAYERS
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--layers="):
			layers.assign(arg.trim_prefix("--layers=").split(","))
		elif not arg.begins_with("--"):
			filter = arg
	var run: int = 0
	var failed: int = 0
	var checks: int = 0
	var started: int = Time.get_ticks_msec()
	for layer: String in layers:
		var dir: String = "res://tests/" + layer
		var files: PackedStringArray = PackedStringArray()
		var d: DirAccess = DirAccess.open(dir)
		if d != null:
			files = d.get_files()
		files.sort()
		for file: String in files:
			if not file.begins_with("test_") or not file.ends_with(".gd"):
				continue
			var script: GDScript = load(dir + "/" + file) as GDScript
			if script == null or not script.can_instantiate():
				print("FAIL  %s/%s  (script does not load)" % [layer, file])
				run += 1
				failed += 1
				continue
			var names: PackedStringArray = PackedStringArray()
			for m: Dictionary in script.get_script_method_list():
				var method: String = m["name"]
				if method.begins_with("test_") and not names.has(method):
					names.append(method)
			for method: String in names:
				var label: String = "%s/%s::%s" % [layer, file.trim_suffix(".gd"), method]
				if filter != "" and not label.contains(filter):
					continue
				var t: TestCase = script.new()
				root.add_child(t)
				var t0: int = Time.get_ticks_msec()
				await t.call(method)
				run += 1
				checks += t.checks
				var ms: int = Time.get_ticks_msec() - t0
				if t.checks == 0:
					t.failures.append("made no checks")
				if t.failures.is_empty():
					print("ok    %s  (%d checks, %d ms)" % [label, t.checks, ms])
				else:
					failed += 1
					print("FAIL  %s" % label)
					for f: String in t.failures:
						print("        ", f)
				t.free()
	print("TEST_RESULT run=%d passed=%d failed=%d checks=%d seconds=%.1f" % [
		run, run - failed, failed, checks, (Time.get_ticks_msec() - started) / 1000.0])
	quit(0 if failed == 0 and run > 0 else 1)
