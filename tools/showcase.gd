extends SceneTree
## Films a stretch of a real duel between two bots from a list of cameras:
## the player's own, and staged ones that keep to the side of the fight.
## Nothing in the fight is changed; only where it is looked at from.
##
##   godot --path . --fixed-fps 60 -s tools/showcase.gd -- <out_dir> trades=fire,water seed=11 clip=<from>-<to>
##         [cuts=<frame>:<shot>,<frame>:<shot>] [step=1] [part=1/1] [tier=ultra] [scan=<first>-<last>] [--window=<W>x<H>]
##
## Shots: player, player_clean (no bars), director (the game's own knockout), side, low, orbit, over_fire, over_water, wide,
## each staged one with - after it for the other side.
## scan= plays whole duels without drawing and prints where everybody was at
## each blow, to choose a fight by. Sound: see tools/duel_shots.gd.

const ToolWindow := preload("res://tools/tool_window.gd")

var _scene: MatchScene
var _frame: int = 0
var _cuts: Array = []
var _shot: String = ""
var _cut_at: int = 0
var _mid := Vector3.ZERO
var _side := Vector3.RIGHT
var _apart: float = 4.0


func _initialize() -> void:
	await process_frame
	var args: PackedStringArray = OS.get_cmdline_user_args()
	await ToolWindow.open(self, args)
	var o: Dictionary[String, String] = {}
	for a: String in args:
		o[a.get_slice("=", 0)] = a.get_slice("=", 1)
	var trades: PackedStringArray = o.get("trades", "fire,water").split(",")
	if o.has("scan"):
		for s: int in range(int(o["scan"].get_slice("-", 0)), int(o["scan"].get_slice("-", 1)) + 1):
			await _scan(trades, s)
		quit(0)
		return
	var out_dir: String = args[0]
	DirAccess.make_dir_recursive_absolute(out_dir)
	for c: String in o.get("cuts", "0:player").split(","):
		_cuts.append([int(c.get_slice(":", 0)), c.get_slice(":", 1)])
	var from: int = int(o["clip"].get_slice("-", 0))
	var to: int = int(o["clip"].get_slice("-", 1))
	var every: int = int(o.get("step", "1"))
	var part: String = o.get("part", "1/1")
	var span: int = to - from
	var k: int = int(part.get_slice("/", 0))
	var n: int = int(part.get_slice("/", 1))
	var first: int = from + span * (k - 1) / n
	to = from + span * k / n
	first += posmod(from - first, every)
	_start(trades, int(o.get("seed", "1")), GraphicsSettings.tier(StringName(o.get("tier", "ultra"))))
	var saved: int = 0
	while _frame < to:
		var keep: bool = _frame >= first and (_frame - first) % every == 0
		var on: bool = keep or (_frame >= first - 4 and _frame < first)
		RenderingServer.render_loop_enabled = on
		root.disable_3d = not on
		_aim()
		await process_frame
		if keep:
			await RenderingServer.frame_post_draw
			if root.get_texture().get_image().save_jpg("%s/f_%05d.jpg" % [out_dir, (_frame - from) / every], 0.95) == OK:
				saved += 1
		_frame += 1
	print("SHOWCASE_RESULT saved=%d" % saved)
	quit(0)


func _start(trades: PackedStringArray, seed_value: int, tier: GraphicsTier) -> void:
	seed(seed_value)
	var cfg: MatchConfig = MatchConfig.duel(StringName(trades[0]), StringName(trades[1]))
	cfg.first_warmup_ticks = DuelDirector.INTRO_TICKS
	cfg.rounds_to_win = 1
	cfg.seed_value = seed_value
	for i: int in 2:
		cfg.combatants[i].controller = &"bot"
		cfg.combatants[i].input_source = DuelistBot.new(seed_value * 31 + i * 7919 + 1, DuelistBot.Level.HARD)
		cfg.combatants[i].display_name = ["Emberwright", "Tidewright"][i] if trades[0] == "fire" else "Bot"
	SeatLooks.dress(cfg)
	_scene = MatchScene.new()
	_scene.follow_seat = 0
	root.add_child(_scene)
	var problems: PackedStringArray = _scene.start(cfg, tier, true, false)
	if not problems.is_empty():
		print("SHOWCASE FAILED: ", problems)
		quit(1)


func _scan(trades: PackedStringArray, seed_value: int) -> void:
	_frame = 0
	_start(trades, seed_value, GraphicsSettings.tier(&"low"))
	var lines: PackedStringArray = []
	_scene.world.combat_event.connect(func(e: CombatEvent) -> void:
		if e.type in [CombatEvent.Type.HIT, CombatEvent.Type.PERFECT_GUARD, CombatEvent.Type.KNOCKOUT, CombatEvent.Type.GUARD_BREAK]:
			var a: Vector2 = _scene.world.fighters[0].pos2()
			var b: Vector2 = _scene.world.fighters[1].pos2()
			lines.append("%d|%d|%s|%d|%s|%.0f|%.1f|%.1f|%.1f|%.1f" % [seed_value, _frame, CombatEvent.Type.keys()[e.type], e.source, e.move_id, e.amount, a.x, a.y, b.x, b.y]))
	while _frame < 60 * 110 and _scene.brawl.phase != BrawlMatch.Phase.MATCH_END:
		await process_frame
		_frame += 1
	for l: String in lines:
		print("SCAN|", l)
	_scene.queue_free()
	await process_frame
	await process_frame


## Put the camera where the shot of this moment has it.
func _aim() -> void:
	var now: Array = _cuts[0]
	for c: Array in _cuts:
		if _frame >= c[0]:
			now = c
	var cut: bool = now[1] != _shot or now[0] != _cut_at
	_shot = now[1]
	_cut_at = now[0]
	var cam: FollowCamera = _scene.camera as FollowCamera
	_scene.hud.visible = _shot == "player"
	if _shot == "director":
		return  # The game's own shot of the last blow.
	if _shot.begins_with("player"):
		if cut:
			cam.stage = 0.0
			cam.stage_pair.clear()
		return
	var f: Fighter = _scene.world.fighters[0]
	var w: Fighter = _scene.world.fighters[1]
	var a: Vector3 = f.get_global_transform_interpolated().origin
	var b: Vector3 = w.get_global_transform_interpolated().origin
	var kind: String = _shot.trim_suffix("-")
	var hand: float = -1.0 if _shot.ends_with("-") else 1.0
	var line: Vector3 = (b - a) * Vector3(1, 0, 1)
	var gap: float = line.length()
	line = line / gap if gap > 0.3 else Vector3.FORWARD
	var mid: Vector3 = (a + b) * 0.5
	# They turn round each other; the camera follows that slowly, or not at all.
	var want: Vector3 = line.cross(Vector3.UP) * hand
	var ease_: float = 1.0 if cut else 0.05
	if cut:
		_side = want
	elif want.dot(_side) < 0.0:
		want = -want
	_side = _side.slerp(want, 1.0 if cut else 0.02).normalized()
	_mid = _mid.lerp(mid, ease_)
	_apart = lerpf(_apart, gap, ease_)
	var t: float = float(_frame - _cut_at) / 60.0
	var eye: Vector3
	var look: Vector3 = _mid + Vector3(0, 1.15, 0)
	var fov: float = 42.0
	match kind:
		"side":
			eye = _mid + _side.rotated(Vector3.UP, 0.25 - 0.06 * t) * (3.6 + _apart * 0.75) + Vector3(0, 1.35, 0)
		"low":
			eye = _mid + _side.rotated(Vector3.UP, 0.55 - 0.05 * t) * (3.0 + _apart * 0.70) + Vector3(0, 0.55, 0)
			look.y = 1.45
			fov = 50.0
		"orbit":
			eye = _mid + _side.rotated(Vector3.UP, 0.7 - 0.28 * t) * (3.6 + _apart * 0.70) + Vector3(0, 1.7, 0)
		"over_fire", "over_water":
			var near: Vector3 = a if kind == "over_fire" else b
			var out: Vector3 = -line if kind == "over_fire" else line
			eye = near + (out * 2.9).rotated(Vector3.UP, 0.42 * hand) + Vector3(0, 1.55, 0)
			look = _mid.lerp(a if near == b else b, 0.35) + Vector3(0, 1.2, 0)
			fov = 46.0
		"wide":
			eye = _mid + _side.rotated(Vector3.UP, 0.4 - 0.05 * t) * (8.5 + _apart * 0.6) + Vector3(0, 3.6, 0)
			fov = 40.0
	var flat := Vector2(eye.x, eye.z)
	var most: float = _scene.world.collision.arena_radius - 0.6
	if flat.length() > most:
		flat = flat.normalized() * most
		eye = Vector3(flat.x, eye.y, flat.y)
	var share: float = 1.0 if cut else 0.14
	cam.stage_eye = cam.stage_eye.lerp(eye, share)
	cam.stage_look = cam.stage_look.lerp(look, share)
	cam.stage_fov = lerpf(cam.stage_fov, fov, share)
	cam.stage_pair.assign([f, w])
	if cut:
		cam.cut_in()
	cam.stage = 1.0
