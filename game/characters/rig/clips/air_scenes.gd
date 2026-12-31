class_name AirScenes
extends ClipSet
## What the Galewright does round the edges of a fight: how one comes on, and
## how one wins and loses. Played by FighterRig.perform().


static func add(c: Dictionary[StringName, RigClip], ready: RigPose) -> void:
	c[&"intro"] = _turns_in(ready)
	c[&"win"] = _lets_it_settle()
	c[&"lose"] = _sits_down(ready)


## Standing easy with the hands folded behind the back.
static func _stand() -> RigPose:
	return p(null, {
		"hip": v(0.02, 0.885, 0.0), "hip_rot": v(-2, 10, -2), "trunk": v(0, -4, 2), "look": v(2, -6, 0),
		"foot_l": v(-0.10, 0, 0.06), "step_l": v(0, 16, 0), "foot_r": v(0.12, 0, -0.04), "step_r": v(0, -18, 0),
		"hand_l": v(0.13, -0.38, -0.17), "hand_r": v(-0.13, -0.36, -0.19), "elbow_l": v(-1, 0.1, -0.3), "elbow_r": v(1, 0.1, -0.3),
		"aim_l": v(1, -0.3, 0), "aim_r": v(-1, -0.3, 0), "face_l": v(0, 0, -1), "face_r": v(0, 0, -1),
		"grip_l": &"loose", "grip_r": &"loose", "expression": &"calm",
	})


## Listens to the wind, opens the arms to it, turns once with it and is in the
## stance.
static func _turns_in(ready: RigPose) -> RigClip:
	var easy: RigPose = _stand()
	var listens: RigPose = p(easy, {"look": v(-6, 34, -8), "trunk": v(-2, 8, 3), "hip": v(-0.02, 0.88, 0)})
	var open: RigPose = p(easy, {
		"look": v(4, 0, 0), "hip": v(0, 0.86, 0), "hip_rot": v(0, 0, 0), "trunk": v(-6, 0, 0),
		"hand_l": v(-0.42, -0.12, 0.14), "hand_r": v(0.42, -0.12, 0.14), "elbow_l": v(-0.6, -0.6, -0.8), "elbow_r": v(0.6, -0.6, -0.8),
		"aim_l": v(-1, 0.1, 0.3), "aim_r": v(1, 0.1, 0.3), "face_l": v(0, 1, 0.2), "face_r": v(0, 1, 0.2), "grip_l": &"palm", "grip_r": &"palm",
	})
	var up: RigPose = p(open, {
		"hip": v(0, 0.895, 0), "step_l": v(14, 10, 0), "step_r": v(14, -10, 0),
		"hand_l": v(-0.20, 0.44, 0.12), "hand_r": v(0.20, 0.44, 0.12), "aim_l": v(0.6, 0.9, 0), "aim_r": v(-0.6, 0.9, 0), "face_l": v(0, -0.6, 0.8), "face_r": v(0, -0.6, 0.8),
		"elbow_l": v(-1, -0.1, -0.1), "elbow_r": v(1, -0.1, -0.1),
	})
	var press: RigPose = p(open, {
		"hip": v(0, 0.70, 0), "trunk": v(10, 20, 0), "hip_rot": v(6, 0, 0),
		"hand_l": v(0.10, -0.24, 0.30), "hand_r": v(-0.06, -0.06, 0.34), "aim_l": v(0.8, 0.1, 0.5), "aim_r": v(-0.8, 0.1, 0.5), "face_l": v(0, -1, 0), "face_r": v(0, -1, 0),
		"elbow_l": v(-1, 0, 0), "elbow_r": v(1, -0.1, 0), "expression": &"fierce",
	})
	return RigClip.timed(&"intro", 105.0).key(0, easy).key(18, listens, SLOW).key(28, listens).key(42, open).key(56, up).key(66, AirClips.spun(press, 0)) \
		.key(74, AirClips.spun(press, 90, {"foot_l": v(-0.10, 0, 0.10), "step_l": v(16, 90, 0), "foot_r": v(0.16, 0.08, 0.26), "step_r": v(10, 60, 0)}, 20)) \
		.key(82, AirClips.spun(press, 200, {"hip": v(0, 0.66, 0), "foot_l": v(0.08, 0.08, -0.06), "step_l": v(20, 220, 0), "foot_r": v(-0.02, 0, 0.16), "step_r": v(14, 190, 0)}, 300)) \
		.key(91, AirClips.wound(p(ready, {"hip": v(0, 0.66, -0.02), "hand_l": v(0.10, -0.06, 0.40)}))).key(98, AirClips.wound(ready)).key(105, AirClips.wound(ready)) \
		.event(74, &"dust", {"bone": &"foot_r", "size": 0.5}).event(90, &"dust", {"bone": &"foot_l", "size": 0.6}) \
		.event(28, &"element_on", {"bones": [&"hand_l", &"hand_r"], "for": 36}).event(40, &"element_round", {"for": 46})


## Wins: the last of the wind comes down with the palms, and the hands go
## away behind the back as if nothing had happened.
static func _lets_it_settle() -> RigClip:
	var easy: RigPose = _stand()
	var gather: RigPose = p(easy, {
		"hip": v(0, 0.84, 0), "trunk": v(-4, 0, 0), "look": v(-6, 0, 0),
		"hand_l": v(-0.36, 0.24, 0.20), "hand_r": v(0.36, 0.24, 0.20), "elbow_l": v(-0.7, -1, 0), "elbow_r": v(0.7, -1, 0),
		"aim_l": v(-0.3, 1, 0.3), "aim_r": v(0.3, 1, 0.3), "face_l": v(0.7, 0, 0.7), "face_r": v(-0.7, 0, 0.7), "grip_l": &"palm", "grip_r": &"palm",
	})
	var over: RigPose = p(gather, {
		"hand_l": v(0.08, 0.26, 0.28), "hand_r": v(-0.08, 0.26, 0.28), "aim_l": v(1, 0.1, 0.1), "aim_r": v(-1, 0.1, 0.1), "face_l": v(0, -1, 0), "face_r": v(0, -1, 0),
		"elbow_l": v(-1, 0, 0), "elbow_r": v(1, 0, 0), "hip": v(0, 0.885, 0),
	})
	var down: RigPose = p(over, {
		"hip": v(0, 0.82, 0), "trunk": v(4, 0, 0), "look": v(10, 0, 0),
		"hand_l": v(0.04, -0.34, 0.24), "hand_r": v(-0.04, -0.34, 0.24), "elbow_l": v(-1, 0.1, -0.2), "elbow_r": v(1, 0.1, -0.2),
	})
	var aside: RigPose = p(easy, {
		"hand_l": v(-0.20, -0.42, 0.02), "hand_r": v(0.20, -0.42, 0.02), "aim_l": v(-0.3, -1, 0), "aim_r": v(0.3, -1, 0),
	})
	var away: RigPose = p(easy, {"look": v(-4, 28, -6), "trunk": v(0, 6, 3), "hip": v(-0.02, 0.88, 0)})
	var breath: RigPose = p(easy, {"hip": v(0.02, 0.875, 0), "trunk": v(-3, -4, 2)})
	return RigClip.timed(&"win", 200.0).key(0, gather).key(16, over).key(44, down, SLOW).key(56, aside).key(68, easy, SLOW).key(90, breath).key(112, away, SLOW) \
		.key(136, p(away, {"trunk": v(-2, 8, 3)})).key(160, easy).key(180, breath).key(200, easy, SLOW) \
		.event(44, &"dust", {"ahead": 0.1, "size": 0.7}) \
		.event(0, &"element_on", {"bones": [&"hand_l", &"hand_r"], "for": 54, "size": 0.65}).event(0, &"element_round", {"for": 36, "high": 1.1})


## Loses: a last half turn that runs out, and down to sit back on the heels.
static func _sits_down(ready: RigPose) -> RigClip:
	var reel: RigPose = p(ready, {
		"hip": v(0.03, 0.78, -0.12), "hip_rot": v(-6, -20, 4), "trunk": v(-8, 10, 6), "look": v(-8, 10, 8), "foot_r": v(0.18, 0, -0.38), "step_r": v(6, -40, 0), "foot_l": v(-0.10, 0, 0.16),
		"hand_l": v(-0.30, -0.10, 0.20), "hand_r": v(0.32, -0.16, 0.04), "elbow_l": v(-0.7, -0.6, -0.5), "elbow_r": v(0.7, -0.6, -0.5),
		"aim_l": v(-0.6, -0.4, 0.6), "aim_r": v(0.8, -0.4, 0.2), "grip_l": &"loose", "grip_r": &"loose", "expression": &"pain",
	})
	var knee: RigPose = p(reel, {
		"hip": v(0.03, 0.44, -0.10), "hip_rot": v(14, 0, 0), "trunk": v(24, 8, -4), "look": v(26, 6, 0),
		"foot_l": v(-0.20, 0, 0.28), "step_l": v(0, 12, 0), "knee_l": v(-0.3, 0.4, 1), "foot_r": v(0.16, 0.02, -0.50), "step_r": v(56, -8, 0), "knee_r": v(0.4, -0.6, 1),
		"hand_l": v(0.0, -0.28, 0.32), "aim_l": v(0.7, -0.4, 0.5), "face_l": v(0, -1, 0), "elbow_l": v(-1, -0.2, 0.2),
		"hand_r": v(0.12, -0.46, 0.12), "aim_r": v(0.2, -0.8, 0.6), "face_r": v(0, -0.4, -1), "elbow_r": v(1, 0, -0.2),
	})
	var heave: RigPose = p(knee, {"hip": v(0.03, 0.46, -0.10), "trunk": v(18, 8, -4), "look": v(16, 6, 0)})
	return RigClip.timed(&"lose", 160.0).key(0, reel).key(14, knee).key(22, p(knee, {"trunk": v(28, 8, -4), "look": v(30, 6, 0)})).key(42, heave, SLOW).key(64, knee, SLOW).key(86, heave, SLOW) \
		.key(108, knee, SLOW).key(132, heave, SLOW).key(160, knee, SLOW).event(14, &"dust", {"bone": &"foot_r", "size": 0.6})
