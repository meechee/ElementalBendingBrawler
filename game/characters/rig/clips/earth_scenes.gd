class_name EarthScenes
extends ClipSet
## What the Stonewrights do round the edges of a fight: how each comes on,
## and how they win and lose. Played by FighterRig.perform(). The mason knocks
## the dust off a pair of hands before starting work; the porter arrives
## loaded and puts it down. Both end up in the same low stance.


static func add(c: Dictionary[StringName, RigClip], ready: RigPose) -> void:
	c[&"intro"] = _mason_starts(ready)
	c[&"intro:earth_porter"] = _porter_unloads(ready)
	c[&"win"] = _foot_on_the_work()
	c[&"win:earth_porter"] = _sits_on_the_load()
	c[&"lose"] = _one_knee(ready)


## Standing easy, weight on one leg.
static func _stand() -> RigPose:
	return p(null, {
		"hip": v(-0.03, 0.885, 0.0), "hip_rot": v(-2, -12, 3), "trunk": v(4, 4, -3), "look": v(4, 6, 0),
		"foot_l": v(-0.18, 0, 0.05), "step_l": v(0, 18, 0), "foot_r": v(0.22, 0, -0.05), "step_r": v(0, -36, 0),
		"hand_l": v(-0.10, -0.44, 0.10), "hand_r": v(0.10, -0.44, 0.10), "elbow_l": v(-1, -0.2, -0.6), "elbow_r": v(1, -0.2, -0.6),
		"grip_l": &"loose", "grip_r": &"loose", "expression": &"calm",
	})


## The wide square horse, fists packed at the hips: where both entrances land.
static func _horse(ready: RigPose) -> RigPose:
	return p(ready, {
		"hip": v(0, 0.54, 0.0), "hip_rot": v(6, 0, 0), "trunk": v(10, 0, 0), "look": v(4, 0, 0),
		"foot_l": v(-0.48, 0, 0.04), "step_l": v(0, 30, 0), "knee_l": v(-1, 0, 0.7), "foot_r": v(0.48, 0, 0.0), "step_r": v(0, -30, 0), "knee_r": v(1, 0, 0.7),
		"hand_l": v(-0.05, -0.33, -0.02), "elbow_l": v(-0.7, 0.1, -1), "aim_l": v(0.1, 0.05, 1), "face_l": v(0, 1, 0),
		"hand_r": v(0.05, -0.33, -0.02), "elbow_r": v(0.7, 0.1, -1), "aim_r": v(-0.1, 0.05, 1), "face_r": v(0, 1, 0),
		"grip_l": &"fist", "grip_r": &"fist", "expression": &"grit",
	})


## Clap, rub, clap, look up; a roll of the neck; then one heavy step out into
## the horse and the bridge hand comes up.
static func _mason_starts(ready: RigPose) -> RigClip:
	var apart: RigPose = p(_stand(), {
		"look": v(24, 2, 0), "trunk": v(8, 4, -3),
		"hand_l": v(0.08, -0.26, 0.28), "hand_r": v(-0.08, -0.26, 0.28), "aim_l": v(0.3, 0.5, 1), "aim_r": v(-0.3, 0.5, 1),
		"face_l": v(1, 0, 0), "face_r": v(-1, 0, 0), "elbow_l": v(-1, -0.4, -0.3), "elbow_r": v(1, -0.4, -0.3), "grip_l": &"palm", "grip_r": &"palm",
	})
	var clap: RigPose = p(apart, {"hand_l": v(0.225, -0.25, 0.30), "hand_r": v(-0.225, -0.25, 0.30), "trunk": v(10, 4, -3)})
	var rub: RigPose = p(clap, {"hand_l": v(0.225, -0.19, 0.31), "hand_r": v(-0.225, -0.30, 0.28), "trunk": v(9, 7, -4)})
	var rub_back: RigPose = p(clap, {"hand_l": v(0.225, -0.30, 0.28), "hand_r": v(-0.225, -0.19, 0.31), "trunk": v(9, 1, -2)})
	var brush: RigPose = p(apart, {"look": v(0, 4, 0), "hand_l": v(-0.14, -0.30, 0.24), "hand_r": v(0.14, -0.30, 0.24), "trunk": v(2, 4, -3)})
	var easy: RigPose = p(_stand(), {"look": v(-2, 6, 0), "expression": &"fierce"})
	var roll_r: RigPose = p(easy, {"look": v(4, 2, 20), "trunk": v(2, 2, 4), "hand_r": v(0.12, -0.42, 0.06), "grip_l": &"fist", "grip_r": &"fist", "hip": v(-0.03, 0.875, 0)})
	var roll_l: RigPose = p(roll_r, {"look": v(4, 8, -20), "trunk": v(2, 6, -7)})
	var lift: RigPose = p(ready, {
		"hip": v(0.10, 0.82, -0.02), "hip_rot": v(-6, 0, -8), "trunk": v(-6, 0, -4), "look": v(4, 0, 0),
		"foot_l": v(-0.34, 0.34, 0.06), "step_l": v(-10, 26, 0), "knee_l": v(-0.9, 0.5, 1), "foot_r": v(0.24, 0, 0.0), "step_r": v(0, -26, 0), "knee_r": v(0.6, 0, 1),
		"hand_l": v(0.16, -0.10, 0.26), "hand_r": v(-0.16, -0.10, 0.26), "aim_l": v(0.6, 0.8, 0.3), "aim_r": v(-0.6, 0.8, 0.3), "face_l": v(0.2, 0, -1), "face_r": v(-0.2, 0, -1),
		"elbow_l": v(-1, -0.6, 0), "elbow_r": v(1, -0.6, 0), "grip_l": &"fist", "grip_r": &"fist", "expression": &"grit", "squash": 1.04,
	})
	var horse: RigPose = _horse(ready)
	var bridge: RigPose = p(horse, {"hip": v(0, 0.58, 0.0), "hip_rot": v(6, -18, 0), "trunk": v(8, 8, 0), "foot_l": v(-0.42, 0, 0.18), "step_l": v(0, 18, 0), "foot_r": v(0.43, 0, -0.15), "step_r": v(0, -45, 0),
		"hand_l": v(0.0, -0.10, 0.34), "aim_l": v(0.05, 1, 0.3), "face_l": v(0.35, -0.1, 1), "elbow_l": v(-0.6, -1, -0.1), "grip_l": &"claw", "expression": &"fierce"})
	return RigClip.timed(&"intro", 105.0).key(0, apart).key(5, clap, HOLD).key(10, rub, HOLD).key(15, rub_back, HOLD).key(20, apart, HOLD).key(25, clap, HOLD).key(30, brush, HOLD) \
		.key(40, easy, SLOW).key(55, roll_r, SLOW).key(65, roll_l, SLOW).key(75, lift, HOLD).key(80, lift, HOLD).key(85, p(horse, {"squash": 0.90, "hip": v(0, 0.48, 0)}), HOLD).key(90, horse, HOLD) \
		.key(95, bridge, HOLD).key(100, ready, HOLD).key(105, ready, HOLD) \
		.event(5, &"puff", {"bone": &"hand_l", "size": 0.34}).event(25, &"puff", {"bone": &"hand_r", "size": 0.42}).event(85, &"crack", {"bone": &"foot_l", "size": 0.8})


## The porter comes on with a block on the shoulder pad, bends the knees under
## it, throws it off, wipes a thumb along the moustache, and steps in.
static func _porter_unloads(ready: RigPose) -> RigClip:
	var laden: RigPose = p(_stand(), {
		"hip": v(-0.04, 0.83, 0.0), "hip_rot": v(2, -8, 4), "trunk": v(8, 4, -9), "look": v(0, 6, -4),
		"foot_l": v(-0.24, 0, 0.08), "foot_r": v(0.26, 0, -0.06),
		"hand_r": v(0.02, 0.34, 0.20), "aim_r": v(-0.7, 0.6, 0.3), "face_r": v(-0.2, -0.6, 0.9), "elbow_r": v(1, -0.3, 0.5), "grip_r": &"palm",
		"hand_l": v(-0.06, -0.34, 0.02), "aim_l": v(0.6, -0.4, 0.6), "face_l": v(0, 0, -1), "elbow_l": v(-1, 0.1, -0.6), "grip_l": &"fist", "expression": &"fierce",
	})
	var breath: RigPose = p(laden, {"hip": v(-0.04, 0.815, 0.0), "trunk": v(10, 4, -10), "look": v(-2, 6, -4)})
	var dip: RigPose = p(laden, {"hip": v(-0.02, 0.66, -0.04), "hip_rot": v(8, -20, 4), "trunk": v(18, -14, -6), "look": v(6, 16, 0), "foot_l": v(-0.34, 0, 0.12), "foot_r": v(0.34, 0, -0.10),
		"hand_l": v(-0.20, -0.30, 0.18), "hand_r": v(-0.02, 0.32, 0.22), "expression": &"grit", "squash": 0.94})
	var shrug: RigPose = p(dip, {"hip": v(0.04, 0.90, 0.10), "hip_rot": v(-6, 24, -4), "trunk": v(-8, 20, 10), "look": v(10, 0, 0), "step_l": v(20, 10, 0),
		"hand_r": v(0.0, 0.26, 0.44), "aim_r": v(0, 0.4, 1), "face_r": v(0, -0.6, 1), "elbow_r": v(1, -0.2, 0), "hand_l": v(-0.30, -0.10, -0.16), "elbow_l": v(-1, 0.4, -0.6), "expression": &"shout", "squash": 1.06, "stretch_r": 1.15, "size_r": 1.15})
	var over: RigPose = p(dip, {"hip": v(0.04, 0.62, 0.10), "hip_rot": v(18, 18, 0), "trunk": v(26, 14, 4), "look": v(16, -6, 0), "foot_r": v(0.30, 0, 0.30), "step_r": v(0, -16, 0), "foot_l": v(-0.36, 0, -0.20), "step_l": v(16, 24, 0),
		"hand_r": v(0.06, -0.30, 0.38), "aim_r": v(0, -0.6, 1), "face_r": v(0, -1, 0), "elbow_r": v(1, 0.2, -0.2), "hand_l": v(-0.34, -0.12, -0.14), "elbow_l": v(-1, 0.5, -0.4), "expression": &"shout", "squash": 0.95})
	var up: RigPose = p(_stand(), {"look": v(-2, 4, 0), "trunk": v(0, 8, 2), "hip_rot": v(-2, 8, -2), "foot_r": v(0.24, 0, 0.10), "foot_l": v(-0.22, 0, -0.06), "expression": &"calm",
		"hand_l": v(0.20, 0.08, 0.24), "aim_l": v(0.7, 0.7, -0.1), "face_l": v(0.3, 0, -1), "elbow_l": v(-1, -0.7, 0.2), "grip_l": &"fist", "hand_r": v(0.14, -0.42, 0.04)})
	var wipe: RigPose = p(up, {"hand_l": v(0.04, 0.10, 0.28), "look": v(-4, 14, -4), "expression": &"fierce"})
	var lift: RigPose = p(ready, {
		"hip": v(-0.10, 0.80, -0.02), "hip_rot": v(-6, 0, 8), "trunk": v(-4, 0, 4), "look": v(4, 0, 0),
		"foot_r": v(0.36, 0.28, 0.06), "step_r": v(-10, -26, 0), "knee_r": v(0.9, 0.5, 1), "foot_l": v(-0.26, 0, 0.0), "step_l": v(0, 26, 0), "knee_l": v(-0.6, 0, 1),
		"hand_l": v(-0.20, -0.16, 0.22), "hand_r": v(0.20, -0.16, 0.22), "aim_l": v(0, 1, 0.3), "aim_r": v(0, 1, 0.3), "face_l": v(1, 0, 0), "face_r": v(-1, 0, 0),
		"elbow_l": v(-1, -0.4, -0.3), "elbow_r": v(1, -0.4, -0.3), "grip_l": &"fist", "grip_r": &"fist", "expression": &"grit", "squash": 1.04,
	})
	var horse: RigPose = _horse(ready)
	return RigClip.timed(&"intro:earth_porter", 105.0).key(0, laden).key(15, breath, SLOW).key(25, laden, SLOW).key(30, dip, HOLD).key(35, dip, HOLD).key(40, shrug, HOLD).key(45, over, HOLD).key(55, over, HOLD) \
		.key(62, up, SLOW).key(70, wipe, SLOW).key(78, wipe, HOLD).key(80, lift, HOLD).key(85, p(horse, {"squash": 0.90, "hip": v(0, 0.48, 0)}), HOLD).key(90, horse, HOLD).key(100, ready, HOLD).key(105, ready, HOLD) \
		.event(0, &"stone_carried", {"block": Vector3(0.62, 0.36, 0.40), "until": 40, "ahead": 0.72, "side": 0.86}).event(85, &"crack", {"bone": &"foot_r", "size": 0.7})


## The mason wins: one stamp brings up a block, a foot goes up on it, and a
## forearm comes to rest on the knee. The job is done.
static func _foot_on_the_work() -> RigClip:
	var easy: RigPose = _stand()
	var lift: RigPose = p(easy, {"hip": v(-0.10, 0.88, -0.02), "hip_rot": v(-6, -6, 6), "trunk": v(0, 4, 0), "look": v(12, -6, 0),
		"foot_r": v(0.24, 0.32, 0.22), "step_r": v(-10, -20, 0), "knee_r": v(0.6, 0.6, 1), "hand_l": v(-0.16, -0.40, 0.06), "hand_r": v(0.18, -0.38, 0.0), "grip_l": &"fist", "grip_r": &"fist", "squash": 1.03})
	var stamp: RigPose = p(easy, {"hip": v(0.02, 0.78, 0.04), "hip_rot": v(8, -8, 0), "trunk": v(10, 4, 0), "look": v(20, -8, 0), "foot_r": v(0.26, 0, 0.16), "step_r": v(0, -20, 0),
		"hand_l": v(-0.20, -0.40, -0.04), "hand_r": v(0.22, -0.38, -0.06), "grip_l": &"fist", "grip_r": &"fist", "squash": 0.95})
	var step: RigPose = p(easy, {
		"hip": v(-0.04, 0.88, 0.02), "hip_rot": v(4, -16, 4), "trunk": v(10, 0, 4), "look": v(6, -4, 0),
		"foot_l": v(-0.16, 0, -0.10), "step_l": v(0, 26, 0), "foot_r": v(0.24, 0.50, 0.40), "step_r": v(-8, -20, 0), "knee_r": v(0.6, 0.6, 1),
		"hand_r": v(0.10, -0.40, 0.18), "hand_l": v(-0.12, -0.40, 0.04),
	})
	var lean: RigPose = p(step, {
		"hip": v(-0.04, 0.85, 0.06), "hip_rot": v(10, -18, 4), "trunk": v(22, -6, 8), "look": v(-4, 10, -4), "foot_r": v(0.24, 0.42, 0.44), "step_r": v(0, -20, 0),
		"hand_r": v(-0.08, -0.34, 0.30), "aim_r": v(-0.9, -0.3, 0.5), "face_r": v(0, -1, 0), "elbow_r": v(1, -0.4, 0.4), "grip_r": &"loose",
		"hand_l": v(-0.05, -0.33, -0.05), "aim_l": v(0.6, -0.3, 0.6), "face_l": v(0, 0, -1), "elbow_l": v(-1, 0.2, -0.6), "grip_l": &"fist",
	})
	var breathe: RigPose = p(lean, {"hip": v(-0.04, 0.84, 0.06), "trunk": v(24, -6, 8), "look": v(-2, 10, -4)})
	var nod: RigPose = p(lean, {"look": v(14, 10, -2)})
	return RigClip.timed(&"win", 200.0).key(0, easy).key(10, lift, HOLD).key(20, stamp, HOLD).key(30, stamp, HOLD).key(35, step, HOLD).key(40, p(lean, {"squash": 0.98}), HOLD).key(45, lean, HOLD) \
		.key(65, breathe, SLOW).key(85, lean, SLOW).key(95, nod, HOLD).key(105, lean, HOLD).key(130, breathe, SLOW).key(155, lean, SLOW).key(180, breathe, SLOW).key(200, lean, SLOW) \
		.event(20, &"stone_set", {"block": Vector3(0.62, 0.42, 0.50), "ahead": 0.42, "side": 0.24}).event(20, &"dust", {"bone": &"foot_r", "size": 0.6})


## The porter wins: heaves a block up behind and sits down on it, elbows on
## the knees. Work over, sit down.
static func _sits_on_the_load() -> RigClip:
	var easy: RigPose = _stand()
	var heel: RigPose = p(easy, {"hip": v(-0.04, 0.82, 0.06), "hip_rot": v(10, 0, 4), "trunk": v(10, 0, 0), "look": v(4, -30, 0),
		"foot_r": v(0.22, 0.06, -0.30), "step_r": v(-14, -20, 0), "hand_l": v(-0.20, -0.38, 0.08), "hand_r": v(0.22, -0.36, -0.10), "grip_l": &"fist", "grip_r": &"fist", "squash": 0.96, "expression": &"grit"})
	var lower: RigPose = p(easy, {
		"hip": v(0, 0.66, -0.22), "hip_rot": v(20, 0, 0), "trunk": v(24, 0, 0), "look": v(4, 0, 0),
		"foot_l": v(-0.30, 0, 0.16), "step_l": v(0, 24, 0), "knee_l": v(-0.8, 0, 1), "foot_r": v(0.30, 0, 0.12), "step_r": v(0, -24, 0), "knee_r": v(0.8, 0, 1),
		"hand_l": v(-0.04, -0.40, 0.22), "hand_r": v(0.04, -0.40, 0.22), "elbow_l": v(-1, 0, -0.3), "elbow_r": v(1, 0, -0.3),
	})
	var seat: RigPose = p(lower, {
		"hip": v(0, 0.535, -0.36), "hip_rot": v(16, 0, 0), "trunk": v(28, 0, 0), "look": v(-6, 0, 0),
		"foot_l": v(-0.34, 0, 0.14), "foot_r": v(0.34, 0, 0.10),
		"hand_l": v(0.16, -0.32, 0.32), "aim_l": v(0.6, -0.5, 0.8), "face_l": v(0, -1, 0.2), "elbow_l": v(-1, -0.5, 0.1), "grip_l": &"loose",
		"hand_r": v(-0.16, -0.32, 0.32), "aim_r": v(-0.6, -0.5, 0.8), "face_r": v(0, -1, 0.2), "elbow_r": v(1, -0.5, 0.1), "grip_r": &"loose",
	})
	var settle: RigPose = p(seat, {"trunk": v(31, 0, 0), "look": v(-4, 0, 0)})
	var wipe: RigPose = p(seat, {"trunk": v(20, 6, 0), "look": v(4, 4, -6), "hand_l": v(0.22, 0.12, 0.24), "aim_l": v(1, 0.5, -0.2), "face_l": v(0, 0.2, -1), "elbow_l": v(-1, -0.4, 0.5)})
	var wiped: RigPose = p(wipe, {"hand_l": v(0.02, 0.16, 0.28), "look": v(-6, -6, 4)})
	return RigClip.timed(&"win:earth_porter", 200.0).key(0, easy).key(10, heel, HOLD).key(25, heel, HOLD).key(30, lower, HOLD).key(40, p(seat, {"squash": 0.96}), HOLD).key(45, seat, HOLD) \
		.key(65, settle, SLOW).key(85, seat, SLOW).key(95, wipe, HOLD).key(105, wiped, SLOW).key(115, seat, HOLD).key(140, settle, SLOW).key(170, seat, SLOW).key(200, settle, SLOW) \
		.event(10, &"stone_set", {"block": Vector3(0.74, 0.44, 0.56), "ahead": -0.42, "side": 0.0}).event(10, &"dust", {"bone": &"foot_r", "size": 0.6}).event(40, &"dust", {"ahead": -0.42, "size": 0.5})


## Beaten on points: a step back, down on one knee, a fist to the floor to
## stay up, and the breath coming hard.
static func _one_knee(ready: RigPose) -> RigClip:
	var sway: RigPose = p(ready, {"hip": v(0.02, 0.78, -0.14), "hip_rot": v(-8, 6, 0), "trunk": v(-10, 10, 4), "look": v(-10, 8, 6), "foot_r": v(0.26, 0, -0.42), "step_r": v(10, -40, 0), "foot_l": v(-0.22, 0, 0.16),
		"hand_l": v(-0.20, -0.30, 0.16), "hand_r": v(0.22, -0.34, 0.06), "elbow_l": v(-1, -0.3, -0.3), "elbow_r": v(1, -0.3, -0.3), "grip_l": &"loose", "grip_r": &"loose", "expression": &"pain"})
	var knee: RigPose = p(ready, {
		"hip": v(0.02, 0.45, -0.08), "hip_rot": v(16, 0, 0), "trunk": v(30, -8, 4), "look": v(34, -4, 0),
		"foot_l": v(-0.26, 0, 0.30), "step_l": v(0, 14, 0), "knee_l": v(-0.4, 0.4, 1), "foot_r": v(0.22, 0.02, -0.52), "step_r": v(56, -10, 0), "knee_r": v(0.5, -0.6, 1),
		"hand_r": v(-0.02, -0.50, 0.26), "aim_r": v(0, -1, 0.1), "face_r": v(0, 0, -1), "elbow_r": v(1, 0, 0.1), "grip_r": &"fist",
		"hand_l": v(0.0, -0.26, 0.34), "aim_l": v(0.8, -0.4, 0.5), "face_l": v(0, -1, 0), "elbow_l": v(-1, -0.3, 0.2), "grip_l": &"loose", "expression": &"pain", "squash": 0.94,
	})
	var heave: RigPose = p(knee, {"squash": 1.0, "hip": v(0.02, 0.475, -0.08), "trunk": v(25, -8, 4), "look": v(26, -4, 0)})
	var out: RigPose = p(knee, {"squash": 1.0, "trunk": v(33, -8, 4), "look": v(36, -4, 0), "expression": &"out"})
	return RigClip.timed(&"lose", 160.0).key(0, sway).key(10, sway, HOLD).key(15, knee, HOLD).key(20, out, HOLD).key(38, heave, SLOW).key(58, out, SLOW).key(78, heave, SLOW).key(100, out, SLOW).key(124, heave, SLOW).key(148, out, SLOW).key(160, out, HOLD) \
		.event(15, &"dust", {"bone": &"foot_r", "size": 0.8}).event(15, &"puff", {"bone": &"hand_r", "size": 0.5})
