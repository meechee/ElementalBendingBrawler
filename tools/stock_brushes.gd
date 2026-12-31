extends SceneTree
## Watches bots fight with every pairing of trades and writes down each shape
## that brush strokes, cracks and dust are cut to, into
## game/vfx/paint/brush_list.gd. The loading screen cuts them all, so that a
## fight does not have to. Run it after changing an effect:
##
##   godot --headless --path . --fixed-fps 60 -s tools/stock_brushes.gd -- [ticks=1800] [seed=1] [fresh]
##
## It adds to the list there is; `fresh` starts it over. About two minutes.

const OUT: String = "res://game/vfx/paint/brush_list.gd"
const HEAD: String = """class_name BrushList
extends RefCounted
## Written by tools/stock_brushes.gd. Run that again after changing an effect;
## do not edit this by hand.

const ALL: Array[Array] = [
"""


func _initialize() -> void:
	await process_frame
	var ticks: int = 1800
	var first: int = 1
	var args: PackedStringArray = OS.get_cmdline_user_args()
	for a: String in args:
		if a.begins_with("ticks="):
			ticks = int(a.trim_prefix("ticks="))
		elif a.begins_with("seed="):
			first = int(a.trim_prefix("seed="))
	var before: int = BrushList.ALL.size()
	if not args.has("fresh"):
		for one: Array in BrushList.ALL:
			BrushStock.noted[var_to_str(one)] = one
	BrushStock.noting = true
	var ids: Array[StringName] = ElementRegistry.ids()
	for i: int in ids.size():
		for j: int in ids.size():
			var cfg: MatchConfig = MatchConfig.duel(ids[i], ids[j])
			cfg.seed_value = first + i * 4 + j
			cfg.rounds_to_win = 1
			# With the entrances and the win.
			cfg.first_warmup_ticks = DuelDirector.INTRO_TICKS
			for k: int in 2:
				cfg.combatants[k].input_source = DuelistBot.new(cfg.seed_value * 31 + k * 7919 + 1, ((i + j + k) % 3) as DuelistBot.Level)
			SeatLooks.dress(cfg)
			var scene := MatchScene.new()
			scene.follow_seat = 0
			root.add_child(scene)
			var problems: PackedStringArray = scene.start(cfg, GraphicsSettings.tier(&"low"), false, false)
			if not problems.is_empty():
				print("STOCK_BRUSHES FAILED: ", problems)
				quit(1)
				return
			for t: int in ticks:
				await process_frame
				if scene.brawl.phase == BrawlMatch.Phase.MATCH_END and t % 200 == 0:
					break
			scene.free()
			print("%s against %s: %d shapes" % [ids[i], ids[j], BrushStock.noted.size()])
	var lines: Array = BrushStock.noted.keys()
	lines.sort()
	var f: FileAccess = FileAccess.open(OUT, FileAccess.WRITE)
	f.store_string(HEAD)
	for line: String in lines:
		f.store_string("\t" + line.replace("\n", "") + ",\n")
	f.store_string("]\n")
	f.close()
	print("STOCK_BRUSHES %d shapes, %d before" % [lines.size(), before])
	quit()
