extends SceneTree
## Plays a real duel between two bots and finds where a body jumps: a hand, a
## foot or the head that goes much further in one tick than in the tick before
## it and the tick after it. Clips are clean on their own (see motion_check);
## this is about the places where one thing runs into another.
##
##   godot --headless --path . --fixed-fps 60 -s tools/rig/fight_jumps.gd -- [trades=air,earth] [seed=5]
##         [ticks=3600] [least=0.18] [show=20] [most=<metres>]
##
## Everything is measured from the fighter's own middle. Each line is one part
## of the body in one clip: how often, the worst one, on which tick, and the
## three steps in metres. With `most`, a jump longer than that fails the run.

const PARTS: Array[StringName] = [&"hips", &"chest", &"head", &"hand_l", &"hand_r", &"foot_l", &"foot_r"]


func _initialize() -> void:
	await process_frame
	var o: Dictionary[String, String] = {"trades": "air,earth", "seed": "5", "ticks": "3600", "least": "0.18", "show": "20", "most": "0"}
	for a: String in OS.get_cmdline_user_args():
		if a.contains("="):
			o[a.get_slice("=", 0)] = a.get_slice("=", 1)
	var cfg: MatchConfig = MatchConfig.duel(StringName(o["trades"].get_slice(",", 0)), StringName(o["trades"].get_slice(",", 1)))
	cfg.seed_value = int(o["seed"])
	for i: int in 2:
		cfg.combatants[i].input_source = DuelistBot.new(cfg.seed_value * 10 + i, DuelistBot.Level.HARD)
	SeatLooks.dress(cfg)
	var scene := MatchScene.new()
	root.add_child(scene)
	var problems: PackedStringArray = scene.start(cfg, GraphicsSettings.tier(&"low"), false, false)
	if not problems.is_empty():
		print("FIGHT_JUMPS FAILED: ", problems)
		quit(1)
		return
	var last := Last.new()
	last.process_priority = 1 << 20
	root.add_child(last)
	var ways: Dictionary[String, Array] = {}
	var found: Dictionary[String, Array] = {}
	# A new round puts them somewhere else. That is a cut, not a movement.
	scene.brawl.round_started.connect(func(_number: int) -> void: ways.clear())
	for i: int in int(o["ticks"]):
		await last.drawn
		for f: Fighter in scene.world.fighters:
			var rig: FighterRig = MoveFx.rig_of(f)
			var clip: String = String(rig.motion.playing().name) if rig.motion.playing() != null else "free"
			for part: StringName in PARTS:
				var key: String = "%d%s" % [f.slot, part]
				var way: Array = ways.get_or_add(key, [])
				way.append([rig.point(part) - rig.body.global_position, clip, scene.world.tick, rig.motion.clip_at])
				if way.size() > 5:
					way.pop_front()
				if way.size() < 5 or way[4][2] - way[0][2] != 4:
					continue
				var steps: Array[float] = []
				for k: int in range(1, 4):
					steps.append((way[k][0] as Vector3).distance_to(way[k + 1][0]))
				var jump: float = steps[1] - maxf(steps[0], steps[2])
				if jump < float(o["least"]):
					continue
				var called: String = "%s %s, %s" % [f.element.id, way[3][1], part]
				var seen: Array = found.get_or_add(called, [0, 0.0, ""])
				seen[0] += 1
				if jump > seen[1]:
					seen[1] = jump
					seen[2] = "tick %d, %.0f into it after %s: %.2f %.2f %.2f" % [way[3][2], way[3][3], way[1][1], steps[0], steps[1], steps[2]]
	var names: Array[String] = found.keys()
	names.sort_custom(func(a: String, b: String) -> bool: return found[a][0] * found[a][1] > found[b][0] * found[b][1])
	var worst: float = 0.0
	var many: int = 0
	for called: String in names:
		worst = maxf(worst, found[called][1])
		many += found[called][0]
	for called: String in names.slice(0, int(o["show"])):
		print("%-40s x%-3d worst %.2f m  %s" % [called, found[called][0], found[called][1], found[called][2]])
	var failed: bool = float(o["most"]) > 0.0 and worst > float(o["most"])
	print("FIGHT_JUMPS jumps=%d worst=%.2f%s" % [many, worst, " FAILED" if failed else ""])
	quit(1 if failed else 0)


## Says when everything else has had its turn this frame.
class Last extends Node:
	signal drawn

	func _process(_delta: float) -> void:
		drawn.emit()
