extends SceneTree
## Plays a short staged fight that shows the marks changing the arena, from
## the player's camera, and saves every second frame as a picture. Join them
## with, for example:
##
##   ffmpeg -framerate 30 -i <out_dir>/f_%04d.png -pix_fmt yuv420p demo.mp4
##
##   godot --path . --fixed-fps 60 -s tools/ground_demo.gd -- <out_dir> [part=<n>/<of>] [tier=<id>] [--window=<W>x<H>]
##
## part=2/4 draws only the second quarter, so four copies can share the work.
## Every attack is a real button press in the real simulation; only where the
## fighters stand at the start is set by hand.

const ToolWindow := preload("res://tools/tool_window.gd")
const LENGTH: int = 840
## [tick, slot, button or 0, move, aim]
## Slots: 0 Emberwright (the player), 1 Tidewright, 2 Galewright, 3 Stonewright.
var _script: Array = []
var _hands: Array[ScriptedInputSource] = []


func _initialize() -> void:
	await process_frame
	var args: PackedStringArray = OS.get_cmdline_user_args()
	await ToolWindow.open(self, args)
	var out_dir: String = args[0] if args.size() > 0 else "tests/visual/out"
	var tier: GraphicsTier = GraphicsSettings.tier(&"high")
	var part: int = 1
	var parts: int = 1
	for a: String in args:
		if a.begins_with("part="):
			part = int(a.trim_prefix("part=").get_slice("/", 0))
			parts = int(a.trim_prefix("part=").get_slice("/", 1))
		elif a.begins_with("tier="):
			tier = GraphicsSettings.tier(StringName(a.trim_prefix("tier=")))
	DirAccess.make_dir_recursive_absolute(out_dir)
	var cfg: MatchConfig = MatchConfig.free_for_all([&"fire", &"water", &"air", &"earth"], &"none")
	for i: int in 4:
		_hands.append(ScriptedInputSource.new())
		cfg.combatants[i].input_source = _hands[i]
		cfg.combatants[i].look = LookRecord.randomised(500 + i * 13)
	var scene := MatchScene.new()
	root.add_child(scene)
	var problems: PackedStringArray = scene.start(cfg, tier, false, false)
	if not problems.is_empty():
		print("GROUND_DEMO FAILED: ", problems)
		quit(1)
		return
	scene.brawl.auto_step = false
	while scene.brawl.phase != BrawlMatch.Phase.FIGHT:
		scene.brawl.step()
	var w: SimWorld = scene.world
	var at: Array[Vector2] = [Vector2(-4.2, 3.6), Vector2(6.0, 3.6), Vector2(4.6, 7.4), Vector2(2.6, 2.0)]
	for i: int in 4:
		w.fighters[i].reset_for_round(at[i], Vector2(1, 0) if i == 0 else Vector2(-1, 0))
		_hands[i].held.aim = w.fighters[i].facing
	scene.camera.queue_free()
	var cam := FollowCamera.new()
	scene.add_child(cam)
	cam.follow(w.fighters[0], w)
	cam.current = true
	scene.vfx.camera = cam
	_write_script()
	var first: int = LENGTH * (part - 1) / parts
	var last: int = LENGTH * part / parts
	if args.has("report"):
		_report(scene)
		return
	var saved: int = 0
	RenderingServer.render_loop_enabled = false
	for tick: int in last:
		_act(tick, w)
		scene.brawl.step()
		# Draw only the frames this part keeps, and two before its first so
		# the renderer has settled. Drawn effects age on the engine's frame
		# clock, so this relies on --fixed-fps.
		var keep: bool = tick >= first and tick % 2 == 0
		RenderingServer.render_loop_enabled = keep or (tick >= first - 4 and tick < first)
		await physics_frame
		if keep:
			await RenderingServer.frame_post_draw
			if root.get_texture().get_image().save_png("%s/f_%04d.png" % [out_dir, tick / 2]) == OK:
				saved += 1
	print("GROUND_DEMO_RESULT saved=%d expected=%d" % [saved, (last + 1) / 2 - (first + 1) / 2])
	quit(0)


## One line for each thing somebody does.
func _write_script() -> void:
	var e: Vector2 = Vector2(1, 0)
	_script = [
		# The Tidewright's wave stops short of the player and leaves water.
		[30, 1, InputRecord.HEAVY, Vector2.ZERO, -e],
		# The player swings fire over it: steam.
		[120, 0, InputRecord.HEAVY, Vector2.ZERO, e],
		# The Tidewright walks into the cloud and is gone.
		[165, 1, 0, -e, -e],
		[243, 1, 0, Vector2.ZERO, -e],
		# The Galewright's ring of wind clears it.
		[250, 2, 0, Vector2(-0.8, -0.55), Vector2(-0.8, -0.55)],
		[300, 2, 0, Vector2.ZERO, Vector2(-1, -0.5).normalized()],
		[320, 2, InputRecord.HEAVY, Vector2.ZERO, Vector2(-1, -0.5).normalized()],
		# The player lights the floor. Wind feeds it and takes it over.
		[390, 0, InputRecord.HEAVY, Vector2.ZERO, e],
		[450, 0, 0, -e, e],
		[470, 0, 0, Vector2.ZERO, e],
		[455, 2, InputRecord.RANGED, Vector2.ZERO, Vector2(-0.786, -0.618)],
		# The Stonewright raises a slab. Sparks light it, more sparks burst it.
		[540, 3, InputRecord.HEAVY, Vector2.ZERO, Vector2(-0.6, 0.8)],
		[620, 0, InputRecord.RANGED, Vector2.ZERO, e],
		[720, 0, InputRecord.RANGED, Vector2.ZERO, e],
	]


func _act(tick: int, _w: SimWorld) -> void:
	for line: Array in _script:
		if line[0] != tick:
			continue
		var hand: ScriptedInputSource = _hands[line[1]]
		hand.held.move = line[3]
		hand.held.aim = line[4]
		if line[2] != 0:
			hand.tap(line[2])


## What happens when, without drawing: for setting the script up.
func _report(scene: MatchScene) -> void:
	var w: SimWorld = scene.world
	var now: Array[int] = [0]
	w.cue.connect(func(cue_name: StringName, at: Vector3, _e: StringName, _d: Dictionary) -> void:
		print("%4d %s (%.1f, %.1f)" % [now[0], cue_name, at.x, at.z]))
	w.combat_event.connect(func(e: CombatEvent) -> void:
		print("%4d event %s %d>%d %s %.0f" % [now[0], CombatEvent.Type.keys()[e.type], e.source, e.target, e.move_id, e.amount]))
	for o: CollisionWorld.Obstacle in w.collision.obstacles:
		print("obstacle ", o.center, " r ", o.radius)
	for tick: int in LENGTH:
		now[0] = tick
		_act(tick, w)
		scene.brawl.step()
		if tick % 60 == 0:
			print("%4d at %s %s" % [tick, ", ".join(w.fighters.map(func(f: Fighter) -> String: return "(%.1f, %.1f)" % [f.pos.x, f.pos.z])),
				"hidden" if w.ground.hides(w.fighters[1], w.fighters[0]) else ""])
	quit(0)
