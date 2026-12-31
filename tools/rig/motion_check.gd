extends SceneTree
## Plays every take of a trade without a window and measures the motion: feet
## that slide while they are planted, parts that jump, numbers that are not
## numbers, poses that ask a leg to be longer than it is, and holds that go
## dead. Run it after every change to a clip.
##
##   godot --headless --path . -s tools/rig/motion_check.gd -- [trade] [take ...]
##
## `kick` is the biggest change of speed from one tick to the next, metres a
## tick, and the tick it is on. A blow landing makes one. A big one anywhere
## else is a pop. `still` is the longest stretch in which nothing moved.
## `held` is the longest one in a move in which the pose hardly changed: the
## body waiting for its own effect to be over.

const PARTS: Array[StringName] = [&"hips", &"head", &"hand_l", &"hand_r", &"foot_l", &"foot_r"]
## Metres above the floor from which a foot no longer drags on it.
const CLEAR: float = 0.012
## Metres a planted foot may creep in a tick before it counts as sliding.
const CREEP: float = 0.004
## Metres a tick, seen from the body, below which a hand or a foot is only
## drifting, and the most ticks a whole move may do no more than that.
const DRIFT: float = 0.012
const HELD: int = 24


func _initialize() -> void:
	await process_frame
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var trade: StringName = StringName(args[0]) if args.size() > 0 else &"earth"
	for gap: String in RigFactory.missing(trade):
		print("%s is not complete: %s" % [trade, gap])
	var stage := MoveStage.new()
	root.add_child(stage)
	stage.build(trade)
	stage.playing = false
	var rig: FighterRig = stage._rigs[0] as FighterRig
	if rig == null:
		print("MOTION_CHECK %s: drawn by the mannequin, nothing to measure" % trade)
		quit(1)
		return
	var bad: int = 0
	for t: MoveTake in stage.takes:
		if args.size() > 1 and not args.slice(1).has(String(t.id)):
			continue
		bad += _measure(stage, rig, t)
	print("MOTION_CHECK %s: %s" % [trade, "%d takes to look at" % bad if bad > 0 else "ok"])
	quit(1 if bad > 0 else 0)


func _measure(stage: MoveStage, rig: FighterRig, t: MoveTake) -> int:
	stage.select(t)
	var finite: bool = true
	var slid: float = 0.0
	var slid_on: int = 0
	var slides: int = 0
	var kicks: Dictionary[StringName, Vector2] = {}
	var was: Dictionary[StringName, Vector3] = {}
	var speed: Dictionary[StringName, Vector3] = {}
	for part: StringName in PARTS:
		was[part] = rig.point(part)
		speed[part] = Vector3.ZERO
		kicks[part] = Vector2.ZERO
	var foot_was: Array[Vector3] = [rig.motion.feet.left.ball(), rig.motion.feet.right.ball()]
	var down_was: Array[bool] = [true, true]
	var still: int = 0
	var longest: int = 0
	var longest_end: int = 0
	var holding: int = 0
	var held: int = 0
	var held_end: int = 0
	for k: int in t.length:
		stage.advance(1)
		for v: Vector3 in rig.motion.row:
			finite = finite and v.is_finite()
		for i: int in 2:
			var f: RigFeet.Foot = rig.motion.feet.feet[i]
			var ball: Vector3 = f.ball()
			# A foot that has just come up for a hop is off the floor already.
			if f.planted and down_was[i] and f.at.y < CLEAR and not rig.motion.skating:
				var d: float = Vector2(ball.x - foot_was[i].x, ball.z - foot_was[i].z).length()
				slides += 1 if d > CREEP else 0
				if d > slid:
					slid = d
					slid_on = k + 1
			down_was[i] = f.planted
			foot_was[i] = ball
		var fastest: float = 0.0
		var in_pose: float = 0.0
		for part: StringName in PARTS:
			var now: Vector3 = rig.point(part)
			in_pose = maxf(in_pose, (rig.motion.root.affine_inverse() * now - rig.motion.root_was.affine_inverse() * was[part]).length())
			var v: Vector3 = now - was[part]
			var kick: float = (v - speed[part]).length()
			if kick > kicks[part].x:
				kicks[part] = Vector2(kick, k + 1)
			fastest = maxf(fastest, v.length())
			was[part] = now
			speed[part] = v
		still = still + 1 if fastest < 0.0002 and rig.fighter.hit_pause == 0 else 0
		if still > longest:
			longest = still
			longest_end = k + 1
		holding = holding + 1 if in_pose < DRIFT and rig._state == &"move" and rig.fighter.hit_pause == 0 else 0
		if holding > held:
			held = holding
			held_end = k + 1
	var line: String = ""
	for part: StringName in PARTS:
		line += "  %s %.2f@%d" % [part, kicks[part].x, int(kicks[part].y)]
	var fails: bool = not finite or slid > 0.03 or longest > 6 or held > HELD
	print("%s %-10s %3d ticks  slide %.3f@%d (%d)  still %d@%d  held %d@%d  kick%s%s" % ["LOOK" if fails else "  ok", t.id, t.length,
		slid, slid_on, slides, longest, longest_end, held, held_end, line, "" if finite else "  NOT A NUMBER"])
	return 1 if fails else 0
