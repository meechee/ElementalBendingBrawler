class_name FireScenes
extends ClipSet
## What the Emberwrights do round the edges of a fight. They cannot stand
## still for long: the entrance is a stretch that turns into a kick, and the
## win is a flame blown out. Played by FighterRig.perform().


static func add(c: Dictionary[StringName, RigClip], ready: RigPose) -> void:
	c[&"intro"] = _loosen_up(ready)
	c[&"win"] = _blow_it_out()
	c[&"lose"] = _burnt_out(ready)


static func _stand() -> RigPose:
	return p(null, {
		"hip": v(0.02, 0.885, 0.0), "hip_rot": v(-2, -16, -3), "trunk": v(2, 6, 3), "look": v(2, 6, 0),
		"foot_l": v(-0.15, 0, 0.08), "step_l": v(0, 10, 0), "foot_r": v(0.16, 0, -0.06), "step_r": v(0, -34, 0),
		"hand_l": v(-0.09, -0.44, 0.10), "hand_r": v(0.10, -0.44, 0.06), "elbow_l": v(-1, -0.2, -0.7), "elbow_r": v(1, -0.2, -0.7),
		"grip_l": &"loose", "grip_r": &"loose", "expression": &"calm",
	})


## Fist into palm; a straight leg swung up to the hand; and the foot that
## comes down from it is already the back foot of the stance.
static func _loosen_up(ready: RigPose) -> RigClip:
	var easy: RigPose = _stand()
	var salute: RigPose = p(easy, {
		"trunk": v(8, 10, 0), "look": v(8, 4, 0),
		"hand_l": v(0.17, -0.10, 0.32), "aim_l": v(0.4, 1, 0.1), "face_l": v(1, 0, -0.2), "elbow_l": v(-1, -0.5, 0), "grip_l": &"palm",
		"hand_r": v(-0.13, -0.10, 0.32), "aim_r": v(-1, 0.1, 0.4), "face_r": v(0, -1, 0), "elbow_r": v(1, -0.3, 0), "grip_r": &"fist",
	})
	var bow: RigPose = p(salute, {"hip_rot": v(6, -10, 0), "trunk": v(18, 6, 0), "look": v(16, 2, 0)})
	var step: RigPose = p(easy, {
		"hip": v(-0.05, 0.86, 0.06), "hip_rot": v(4, -14, 0), "trunk": v(4, 0, 0), "foot_l": v(-0.11, 0, 0.16), "foot_r": v(0.13, 0.03, -0.32), "step_r": v(40, -14, 0),
		"hand_l": v(-0.16, 0.10, 0.36), "hand_r": v(0.20, -0.34, -0.16), "elbow_l": v(-1, -0.5, 0), "grip_l": &"palm", "grip_r": &"palm", "expression": &"fierce",
	})
	var swing: RigPose = p(step, {
		"hip": v(-0.05, 0.87, 0.12), "hip_rot": v(-14, 14, 3), "trunk": v(10, -4, 0), "look": v(4, 0, 0), "foot_l": v(-0.10, 0, 0.12), "step_l": v(10, 24, 0),
		"foot_r": v(0.02, 1.36, 0.66), "step_r": v(-6, 0, 0), "knee_r": v(0, 1, 0.4),
		"hand_l": v(-0.30, 0.02, -0.14), "elbow_l": v(-0.8, -0.2, -1), "hand_r": v(-0.10, 0.10, 0.48), "elbow_r": v(1, -0.4, 0),
	})
	var fold_leg: RigPose = p(swing, {"hip": v(-0.04, 0.84, 0.10), "hip_rot": v(-2, -10, 0), "foot_r": v(0.12, 0.55, 0.10), "step_r": v(20, -14, 0), "hand_r": v(0.06, -0.16, 0.30), "hand_l": v(-0.12, -0.16, 0.16)})
	var low: RigPose = p(ready, {"hip": v(0, 0.55, -0.03), "trunk": v(12, 14, -5)})
	return RigClip.timed(&"intro", 105.0).key(0, easy).key(14, salute, FLOW).key(24, bow, FLOW).key(34, salute, FLOW).key(44, step, FLOW).key(54, swing, FLOW).key(63, fold_leg, FLOW) \
		.key(76, low, FLOW).key(92, ready, FLOW).key(105, ready, FLOW).event(75, &"dust", {"bone": &"foot_r", "size": 0.6}) \
		.event(13, &"spark_flash", {"bone": &"hand_r", "size": 0.7}).event(13, &"element_on", {"bones": [&"hand_r"], "for": 34}) \
		.event(44, &"element_on", {"bones": [&"foot_r"], "for": 26, "size": 0.85}).event(72, &"element_on", {"bones": [&"hand_l", &"hand_r"], "for": 40})


## The last flame is still on the fist. Brought up, looked at, blown out;
## the arm drops, the shoulders settle, the chin comes up.
static func _blow_it_out() -> RigClip:
	var easy: RigPose = _stand()
	var up: RigPose = p(easy, {"look": v(8, -6, 0), "trunk": v(4, 2, 2), "hand_r": v(-0.04, 0.02, 0.28), "elbow_r": v(0.9, -1, 0), "aim_r": v(-0.2, 1, 0.1), "face_r": v(0, 0, -1), "grip_r": &"fist",
		"hand_l": v(-0.06, -0.31, -0.02), "aim_l": v(0.5, -0.4, 0.6), "face_l": v(0, 0, -1), "elbow_l": v(-1, 0.2, -0.6), "grip_l": &"fist"})
	var breath: RigPose = p(up, {"hip": v(0.02, 0.89, -0.02), "trunk": v(-6, 2, 2), "look": v(2, -6, 0)})
	var blow: RigPose = p(up, {"hip": v(0.01, 0.875, 0.02), "trunk": v(12, 0, 0), "look": v(16, -8, 0), "expression": &"shout"})
	var fling: RigPose = p(up, {"trunk": v(2, -6, 3), "look": v(0, 8, 0), "hand_r": v(0.26, -0.36, 0.06), "elbow_r": v(1, -0.2, -0.6), "aim_r": v(0.3, -1, 0.1), "grip_r": &"loose", "expression": &"fierce"})
	var proud: RigPose = p(fling, {"hip": v(0.025, 0.885, 0.0), "trunk": v(-3, 8, 3), "look": v(-6, 8, 2), "hand_r": v(0.05, -0.31, -0.02), "aim_r": v(-0.5, -0.4, 0.6), "face_r": v(0, 0, -1), "elbow_r": v(1, 0.2, -0.6), "grip_r": &"fist"})
	var settle: RigPose = p(proud, {"hip": v(0.025, 0.877, 0.0), "trunk": v(0, 8, 3), "look": v(-4, 8, 2)})
	return RigClip.timed(&"win", 200.0).key(0, easy).key(16, up, FLOW).key(34, breath, FLOW).key(44, blow, FLOW).key(56, blow, FLOW).key(68, fling, FLOW).key(84, proud, FLOW) \
		.key(108, settle, SLOW).key(132, proud, SLOW).key(156, settle, SLOW).key(180, proud, SLOW).key(200, settle, SLOW).event(46, &"puff", {"bone": &"hand_r", "size": 0.4, "blown": true}) \
		.event(0, &"element_on", {"bones": [&"hand_r"], "for": 47}).event(44, &"spark_flash", {"bone": &"hand_r", "size": 0.8})


## The fire has gone out: a step that does not hold, down on the back knee,
## both hands on the front one, and the head stays down.
static func _burnt_out(ready: RigPose) -> RigClip:
	var sway: RigPose = p(ready, {"hip": v(0.03, 0.78, -0.10), "hip_rot": v(-6, -20, 3), "trunk": v(-8, 4, 5), "look": v(-8, 6, 6), "foot_l": v(-0.16, 0, 0.26), "foot_r": v(0.20, 0, -0.38),
		"hand_l": v(-0.20, -0.34, 0.14), "hand_r": v(0.22, -0.36, 0.0), "elbow_l": v(-1, -0.3, -0.4), "elbow_r": v(1, -0.3, -0.4), "aim_l": v(0, 0, 0), "aim_r": v(0, 0, 0), "face_l": v(0, 0, 0), "face_r": v(0, 0, 0),
		"grip_l": &"loose", "grip_r": &"loose", "expression": &"pain"})
	var knee: RigPose = p(sway, {
		"hip": v(0.01, 0.46, -0.06), "hip_rot": v(14, -8, 0), "trunk": v(24, 4, 0), "look": v(34, 4, 0),
		"foot_l": v(-0.17, 0, 0.32), "step_l": v(0, 6, 0), "knee_l": v(-0.3, 0.5, 1), "foot_r": v(0.16, 0.02, -0.50), "step_r": v(56, -8, 0), "knee_r": v(0.3, -0.7, 1),
		"hand_l": v(0.0, -0.27, 0.34), "aim_l": v(0.4, -0.5, 0.8), "face_l": v(0, -1, 0), "elbow_l": v(-1, -0.2, 0.1),
		"hand_r": v(-0.22, -0.25, 0.36), "aim_r": v(-0.6, -0.4, 0.7), "face_r": v(0, -1, 0), "elbow_r": v(1, -0.2, 0.1),
	})
	var heave: RigPose = p(knee, {"hip": v(0.01, 0.482, -0.06), "trunk": v(18, 4, 0), "look": v(27, 4, 0)})
	var out: RigPose = p(knee, {"trunk": v(27, 4, 0), "look": v(37, 4, 0), "expression": &"out"})
	return RigClip.timed(&"lose", 160.0).key(0, sway).key(9, p(sway, {"hip": v(0.04, 0.74, -0.12)}), FLOW).key(20, knee, FLOW).key(28, out, FLOW).key(46, heave, SLOW).key(66, out, SLOW).key(86, heave, SLOW) \
		.key(108, out, SLOW).key(132, heave, SLOW).key(150, out, SLOW).key(160, out, FLOW).event(20, &"dust", {"bone": &"foot_r", "size": 0.6})
