extends SceneTree
## Plays a real duel between two bots and times every frame, to find the ones
## that would be seen as a stutter: a fight that runs at a steady rate in the
## tests can still hang for a tenth of a second when an effect is built.
##
##   godot --headless --path . --fixed-fps 60 -s tools/frame_times.gd -- [seed=3] [levels=1,1] [trades=earth,earth]
##         [tier=ultra] [ticks=3600] [slow=8] [show=20] [most=<ms>]
##
## One frame is one tick here, however long it takes. Without a screen it
## times the processor's work alone: scripts, meshes, nodes, sounds. Prints
## the slowest frames with what happened on them, and the share of the time
## each kind of moment takes. With `most`, any frame after the first second
## that takes longer than that many milliseconds fails the run.

var _on: Array[String] = []
## What was put into the scene on this frame: the scripts of the new nodes.
var _new: Dictionary[String, int] = {}


func _initialize() -> void:
	await process_frame
	var o: Dictionary[String, String] = {"seed": "3", "levels": "1,1", "trades": "earth,earth", "tier": "ultra",
		"ticks": "3600", "slow": "8", "show": "20", "most": "0"}
	for a: String in OS.get_cmdline_user_args():
		if a.contains("="):
			o[a.get_slice("=", 0)] = a.get_slice("=", 1)
	var cfg: MatchConfig = MatchConfig.duel(StringName(o["trades"].get_slice(",", 0)), StringName(o["trades"].get_slice(",", 1)))
	cfg.seed_value = int(o["seed"])
	for i: int in 2:
		cfg.combatants[i].input_source = DuelistBot.new(cfg.seed_value * 10 + i, int(o["levels"].get_slice(",", i)) as DuelistBot.Level)
	SeatLooks.dress(cfg)
	var scene := MatchScene.new()
	root.add_child(scene)
	var problems: PackedStringArray = scene.start(cfg, GraphicsSettings.tier(StringName(o["tier"])), true, false)
	if not problems.is_empty():
		print("FRAME_TIMES FAILED: ", problems)
		quit(1)
		return
	scene.world.cue.connect(func(cue: StringName, _at: Vector3, _e: StringName, _d: Dictionary) -> void: _on.append(String(cue)))
	scene.world.combat_event.connect(func(e: CombatEvent) -> void: _on.append(CombatEvent.Type.keys()[e.type].to_lower()))
	# The same as the loading curtain does in a real match.
	var stage: Node3D = scene.vfx.prewarm()
	BrushStock.fill()
	for i: int in 8:
		await process_frame
	stage.queue_free()
	node_added.connect(_on_node)
	var times := PackedFloat32Array()
	var slow: Array[Array] = []
	for i: int in 60:
		await process_frame
	var last: int = Time.get_ticks_usec()
	for i: int in int(o["ticks"]):
		_on.clear()
		_new.clear()
		var nodes: int = get_node_count()
		await process_frame
		var now: int = Time.get_ticks_usec()
		var ms: float = (now - last) / 1000.0
		last = now
		times.append(ms)
		if ms >= float(o["slow"]):
			slow.append([ms, scene.world.tick, get_node_count() - nodes, _on.duplicate(), _new.duplicate()])
	slow.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	for s: Array in slow.slice(0, int(o["show"])):
		var built := PackedStringArray()
		for script: String in s[4]:
			built.append("%s x%d" % [script, s[4][script]] if s[4][script] > 1 else script)
		print("%6.1f ms  tick %5d  %+4d nodes  %s  [%s]" % [s[0], s[1], s[2], ", ".join(PackedStringArray(s[3])), ", ".join(built)])
	var sorted := times.duplicate()
	sorted.sort()
	var n: int = sorted.size()
	var over := 0
	for ms: float in times:
		over += int(ms > float(o["slow"]))
	var most: float = float(o["most"])
	var failed: bool = most > 0.0 and sorted[n - 1] > most
	print("FRAME_TIMES frames=%d median=%.2f p99=%.2f worst=%.1f over_%s_ms=%d%s" % [n, sorted[n / 2], sorted[n * 99 / 100], sorted[n - 1],
		o["slow"], over, " FAILED" if failed else ""])
	quit(1 if failed else 0)


func _on_node(node: Node) -> void:
	var script: Script = node.get_script()
	var called: String = script.resource_path.get_file().get_basename() if script != null else node.get_class()
	_new[called] = _new.get(called, 0) + 1
