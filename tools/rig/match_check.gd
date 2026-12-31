extends SceneTree
## Hard bots fight whole duels, and every body in them is measured on every
## tick: parts that jump, feet that slide while they are planted, a body
## that snaps round, and hands, heads and knees under the floor. The move
## viewer shows a move on its own; this finds what goes wrong between them.
##
##   godot --headless --path . -s tools/rig/match_check.gd -- [pair=earth,fire] [seed=1] [matches=1] [top=25]
##
## Each line is one kind of fault: how often, the worst one, and where that
## was, as at=<match>:<tick>:<slot>. To look at it, the same command with a
## window and that place:
##
##   godot --path . --fixed-fps 60 -s tools/rig/match_check.gd -- --window=640x360 pair=earth,fire seed=1 \
##       at=1:812:0 out=x.png [before=8] [after=12] [every=1] [yaw=90] [tilt=6] [size=2.6] [y=0.9] [both=0]

const ToolWindow := preload("res://tools/tool_window.gd")
const StripSheet := preload("res://tools/rig/strip_sheet.gd")
const PARTS: Array[StringName] = [&"hips", &"head", &"hand_l", &"hand_r", &"foot_l", &"foot_r", &"shin_l", &"shin_r", &"fore_l", &"fore_r"]
## Metres a part may cover in one tick more than in the ticks round it. A blow
## has a run-up and a follow-through; a jump has neither.
const SPIKE: float = 0.10
## Metres one way and straight back again, two ticks running.
const SHAKE: float = 0.05
const SLIDE: float = 0.02
## Degrees the whole body may turn in a tick.
const SNAP: float = 24.0
const UNDER: float = -0.05


class Watch:
	var rig: FighterRig
	var was: PackedVector3Array
	var v1: PackedVector3Array
	var v2: PackedVector3Array
	var seen: int = 0
	var yaw: float = 0.0
	var feet: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
	var planted: Array[bool] = [false, false]
	var state: String = ""
	var state_was: String = ""


## what -> [count, worst, where, how bad one of its size is, how bad all of them are]
var _faults: Dictionary[String, Array] = {}
var _ticks: int = 0


func _initialize() -> void:
	var opt: Dictionary[String, String] = {"pair": "earth,fire", "seed": "1", "matches": "1", "top": "25", "at": "", "out": "", "before": "8", "after": "12",
		"every": "1", "yaw": "90", "tilt": "6", "size": "2.6", "y": "0.9", "cell": "260x240", "cols": "10", "both": "0"}
	var args: PackedStringArray = OS.get_cmdline_user_args()
	for a: String in args:
		if a.contains("="):
			opt[a.get_slice("=", 0)] = a.get_slice("=", 1)
	if opt["out"] != "":
		await ToolWindow.open(self, args)
	else:
		await process_frame
	var only: int = int(opt["at"].get_slice(":", 0)) if opt["at"] != "" else 0
	for i: int in int(opt["matches"]):
		if only == 0:
			_play(opt, i + 1)
	if only > 0:
		await _show(opt, only)
	else:
		var names: Array = _faults.keys()
		names.sort_custom(func(a: String, b: String) -> bool: return _faults[a][1] * _faults[a][3] > _faults[b][1] * _faults[b][3])
		for n: String in names.slice(0, int(opt["top"])):
			print("  %-70s %3d times, worst %.2f at=%s" % [n, _faults[n][0], _faults[n][1], _faults[n][2]])
		var times: int = 0
		var much: float = 0.0
		for n: String in names:
			times += _faults[n][0]
			much += _faults[n][4]
		print("MATCH_CHECK pair=%s seed=%s ticks=%d kinds=%d faults=%d weight=%.0f" % [opt["pair"], opt["seed"], _ticks, names.size(), times, much])
	quit()


func _set_up(opt: Dictionary[String, String], number: int) -> Array:
	var cfg: MatchConfig = MatchConfig.duel(StringName(opt["pair"].get_slice(",", 0)), StringName(opt["pair"].get_slice(",", 1)))
	cfg.seed_value = int(opt["seed"]) + number - 1
	cfg.rounds_to_win = 1
	cfg.warmup_ticks = 30
	for k: int in 2:
		cfg.combatants[k].input_source = DuelistBot.new(cfg.seed_value * 31 + k * 7919 + 1, DuelistBot.Level.HARD)
	var world := SimWorld.new()
	root.add_child(world)
	var arena := Quarrelstone.new()
	root.add_child(arena)
	arena.build(world, false)
	var m := BrawlMatch.new()
	m.auto_step = false
	root.add_child(m)
	m.setup(cfg, world, arena)
	var rigs: Array[FighterRig] = []
	for f: Fighter in world.fighters:
		var rig := FighterRig.new()
		rig.bind(f)
		# Only the bodies are looked at, so nothing they throw up is made.
		rig.fx_root = null
		rigs.append(rig)
	return [m, world, arena, rigs]


func _play(opt: Dictionary[String, String], number: int) -> void:
	var made: Array = _set_up(opt, number)
	var m: BrawlMatch = made[0]
	var watches: Array[Watch] = []
	for rig: FighterRig in made[3]:
		var w := Watch.new()
		w.rig = rig
		for k: int in PARTS.size():
			w.was.append(Vector3.ZERO)
			w.v1.append(Vector3.ZERO)
			w.v2.append(Vector3.ZERO)
		watches.append(w)
	var tick: int = 0
	while m.phase != BrawlMatch.Phase.MATCH_END and tick < 150 * Sim.TICK_RATE:
		m.step()
		tick += 1
		for w: Watch in watches:
			w.rig.advance()
			_look_at(w, "%d:%d:%d" % [number, tick, w.rig.fighter.slot])
	_ticks += tick
	for n: Node in [made[0], made[1], made[2]]:
		n.free()


func _look_at(w: Watch, where: String) -> void:
	var rig: FighterRig = w.rig
	var doing: String = String(rig._state)
	if rig._state == &"move" and rig.clip != null:
		doing = String(rig.clip.name)
	if doing != w.state:
		w.state_was = w.state
		w.state = doing
	var what: String = "%s: %s%s" % [rig._trade, w.state, " (from %s)" % w.state_was if rig._since < 12 and w.state_was != "" else ""]
	w.seen = 0 if rig.motion.cut else w.seen + 1
	var yaw: float = rad_to_deg(rig.motion.root.basis.get_euler().y)
	if w.seen > 1:
		_note("%s: the body turns, degrees" % what, absf(wrapf(yaw - w.yaw, -180.0, 180.0)), SNAP, where)
	w.yaw = yaw
	for i: int in PARTS.size():
		var now: Vector3 = rig.body.bones[rig.body.model.bone(PARTS[i])].origin
		var v: Vector3 = now - w.was[i]
		if w.seen > 3:
			# The tick in the middle of the last three.
			var here: float = w.v1[i].length()
			_note("%s: %s jumps" % [what, PARTS[i]], here - maxf(v.length(), w.v2[i].length()), SPIKE, where)
			if v.dot(w.v1[i]) < -0.5 * v.length() * here:
				_note("%s: %s shakes" % [what, PARTS[i]], minf(v.length(), here), SHAKE, where)
		if rig.fighter.pos.y <= 0.0:
			_note("%s: %s under the floor" % [what, PARTS[i]], -(rig.motion.root * now).y, -UNDER, where)
		w.v2[i] = w.v1[i]
		w.v1[i] = v
		w.was[i] = now
	for i: int in 2:
		var foot: RigFeet.Foot = rig.motion.feet.feet[i]
		var ball: Vector3 = foot.ball()
		if foot.planted and w.planted[i] and foot.at.y < 0.012 and not rig.motion.skating and w.seen > 1:
			_note("%s: a planted foot slides" % what, Vector2(ball.x - w.feet[i].x, ball.z - w.feet[i].z).length(), SLIDE, where)
		w.planted[i] = foot.planted
		w.feet[i] = ball


func _note(what: String, much: float, most: float, where: String) -> void:
	if much <= most:
		return
	var f: Array = _faults.get_or_add(what, [0, 0.0, "", 1.0 / most, 0.0])
	f[0] += 1
	f[4] += much / most
	if much > f[1]:
		f[1] = much
		f[2] = where


func _show(opt: Dictionary[String, String], number: int) -> void:
	var made: Array = _set_up(opt, number)
	var m: BrawlMatch = made[0]
	for body: Node in (made[1] as Node).find_children("*", "", true, false) + (made[2] as Node).find_children("*", "", true, false):
		if body is Cover:
			(body as Cover).visible = false
	(made[2] as Node3D).visible = false
	var at: int = int(opt["at"].get_slice(":", 1))
	var slot: int = int(opt["at"].get_slice(":", 2))
	var rigs: Array[FighterRig] = made[3]
	rigs[1 - slot].body.visible = opt["both"] == "1"
	var view: StripSheet = StripSheet.new()
	root.add_child(view)
	view.open(root.find_world_3d(), Vector2i(int(opt["cell"].get_slice("x", 0)), int(opt["cell"].get_slice("x", 1))), float(opt["size"]))
	root.disable_3d = true
	RenderingServer.render_loop_enabled = false
	Stepped.tick_override = 0
	Stepped.part_override = 1.0
	var ahead := Vector3.ZERO
	for tick: int in range(1, at + int(opt["after"]) + 1):
		m.step()
		Stepped.tick_override = tick
		for rig: FighterRig in rigs:
			rig.advance()
		if tick >= at - int(opt["before"]) and (tick - at) % int(opt["every"]) == 0:
			var f: Fighter = rigs[slot].fighter
			if ahead == Vector3.ZERO:
				ahead = Vector3(f.facing.x, 0, f.facing.y)
			view.look(Vector3(f.pos.x, float(opt["y"]), f.pos.z), ahead, float(opt["yaw"]), float(opt["tilt"]))
			var doing: String = String(rigs[slot]._state)
			if doing == "move" and rigs[slot].clip != null:
				doing = String(rigs[slot].clip.name).trim_prefix(String(rigs[slot]._trade) + "_")
			await view.shoot("%d %s" % [tick, doing.left(18)])
	view.finish(opt["out"], int(opt["cols"]))
	print("strip %s" % opt["out"])
