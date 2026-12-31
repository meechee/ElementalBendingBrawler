class_name WaterScenes
extends ClipSet
## What the Tidewright does round the edges of a fight. It opens and closes
## the way a tai chi form does: the arms float up and settle to begin, and
## everything is gathered in and set down to end.


static func add(c: Dictionary[StringName, RigClip], ready: RigPose) -> void:
	c[&"intro"] = _opens(ready)
	c[&"win"] = _closes()
	c[&"lose"] = _sinks(ready)


## Upright, feet under the shoulders, arms hanging round.
static func _stand() -> RigPose:
	return p(null, {
		"hip": v(0, 0.875, 0), "hip_rot": v(0, 0, 0), "trunk": v(2, 0, 0), "look": v(3, 0, 0),
		"foot_l": v(-0.15, 0, 0.01), "step_l": v(0, 6, 0), "foot_r": v(0.15, 0, -0.01), "step_r": v(0, -6, 0),
		"hand_l": v(-0.13, -0.44, 0.08), "hand_r": v(0.13, -0.44, 0.08), "elbow_l": v(-1, -0.1, -0.4), "elbow_r": v(1, -0.1, -0.4),
		"aim_l": v(0, -1, 0.3), "aim_r": v(0, -1, 0.3), "face_l": v(0.3, 0, -1), "face_r": v(-0.3, 0, -1),
		"grip_l": &"loose", "grip_r": &"loose", "expression": &"calm",
	})


static func _opens(ready: RigPose) -> RigClip:
	var s: RigPose = _stand()
	var float_: RigPose = p(s, {
		"hip": v(0, 0.885, 0), "trunk": v(-3, 0, 0), "hand_l": v(-0.02, 0.0, 0.44), "hand_r": v(0.02, 0.0, 0.44),
		"aim_l": v(0, -0.5, 1), "aim_r": v(0, -0.5, 1), "face_l": v(0, -1, -0.3), "face_r": v(0, -1, -0.3),
	})
	var settle: RigPose = p(s, {
		"hip": v(0, 0.78, -0.02), "trunk": v(5, 0, 0), "hand_l": v(-0.04, -0.30, 0.24), "hand_r": v(0.04, -0.30, 0.24),
		"aim_l": v(0, 0.3, 1), "aim_r": v(0, 0.3, 1), "face_l": v(0, -1, 0.2), "face_r": v(0, -1, 0.2), "grip_l": &"palm", "grip_r": &"palm",
	})
	var ball: RigPose = p(settle, {
		"hip": v(0.10, 0.75, -0.04), "hip_rot": v(0, -30, 0), "trunk": v(4, -10, 0),
		"foot_l": v(-0.08, 0.08, 0.04), "step_l": v(24, 0, 0), "foot_r": v(0.18, 0, -0.10), "step_r": v(0, -44, 0),
		"hand_r": v(0.02, -0.02, 0.32), "aim_r": v(-0.9, 0.1, 0.4), "face_r": v(0, -1, 0), "hand_l": v(0.20, -0.32, 0.22), "aim_l": v(0.9, 0, 0.4), "face_l": v(0, 1, 0),
	})
	var step: RigPose = p(ready, {
		"hip": v(0.04, 0.66, -0.08), "foot_l": v(-0.16, 0.0, 0.48), "step_l": v(-14, 4, 0), "hand_l": v(0.14, -0.14, 0.36), "hand_r": v(0.08, -0.16, 0.22), "grip_r": &"palm",
	})
	return RigClip.timed(&"intro", 105.0).key(0, s).key(30, float_).key(52, settle).key(70, ball).key(88, step).key(105, ready, FLOW) \
		.event(4, &"element_on", {"bones": [&"hand_l", &"hand_r"], "for": 96}).event(44, &"element_round", {"for": 34, "size": 0.42, "high": 0.8, "turns": 1.4})


static func _closes() -> RigClip:
	var s: RigPose = _stand()
	var open: RigPose = p(s, {
		"hip": v(0, 0.84, 0), "trunk": v(-2, 0, 0), "look": v(0, 0, 0), "hand_l": v(-0.40, -0.10, 0.14), "hand_r": v(0.40, -0.10, 0.14),
		"aim_l": v(-1, 0, 0.3), "aim_r": v(1, 0, 0.3), "face_l": v(0, 1, 0.3), "face_r": v(0, 1, 0.3), "grip_l": &"palm", "grip_r": &"palm",
	})
	var over: RigPose = p(open, {
		"hip": v(0, 0.88, 0), "trunk": v(-6, 0, 0), "look": v(-8, 0, 0), "hand_l": v(-0.14, 0.40, 0.22), "hand_r": v(0.14, 0.40, 0.22),
		"aim_l": v(0.6, 0.9, 0), "aim_r": v(-0.6, 0.9, 0), "face_l": v(0.4, -0.8, 0), "face_r": v(-0.4, -0.8, 0), "elbow_l": v(-1, 0, 0), "elbow_r": v(1, 0, 0),
	})
	var down: RigPose = p(over, {
		"hip": v(0, 0.86, 0), "trunk": v(3, 0, 0), "look": v(4, 0, 0), "hand_l": v(0.08, -0.14, 0.26), "hand_r": v(-0.08, -0.14, 0.26),
		"aim_l": v(0.9, -0.1, 0.2), "aim_r": v(-0.9, -0.1, 0.2), "face_l": v(0, -1, 0), "face_r": v(0, -1, 0), "elbow_l": v(-1, -0.2, -0.2), "elbow_r": v(1, -0.2, -0.2),
	})
	var folded: RigPose = p(s, {
		"hip": v(-0.03, 0.88, 0), "hip_rot": v(0, -14, 2), "trunk": v(2, 6, -2), "look": v(-2, 6, 0),
		"foot_l": v(-0.16, 0, 0.10), "step_l": v(0, 10, 0), "foot_r": v(0.15, 0, -0.06), "step_r": v(0, -30, 0),
		"hand_r": v(0.12, -0.30, -0.12), "elbow_r": v(1, 0, -0.6), "aim_r": v(-0.9, -0.2, -0.4), "face_r": v(0, 0, -1),
		"hand_l": v(-0.10, -0.42, 0.12),
	})
	var breathe: RigPose = p(folded, {"hip": v(-0.03, 0.873, 0), "trunk": v(4, 6, -2), "look": v(0, 6, 0)})
	return RigClip.timed(&"win", 200.0).key(0, s).key(24, open).key(50, over).key(78, down).key(100, folded, SLOW) \
		.key(125, breathe, SLOW).key(150, folded, SLOW).key(175, breathe, SLOW).key(200, folded, SLOW) \
		.event(4, &"element_on", {"bones": [&"hand_l", &"hand_r"], "for": 88, "drop": 38}).event(88, &"splash", {"ahead": 0.36, "size": 0.7})


## Down onto the back heel, one palm to the floor, the breath going in and out.
static func _sinks(ready: RigPose) -> RigClip:
	var sway: RigPose = p(ready, {
		"hip": v(0.03, 0.62, -0.12), "hip_rot": v(-6, -10, 0), "trunk": v(-8, 10, 4), "look": v(-8, 8, 5),
		"hand_l": v(-0.24, -0.18, 0.24), "hand_r": v(0.26, -0.24, 0.10), "grip_l": &"loose", "grip_r": &"loose", "expression": &"pain",
	})
	var knee: RigPose = p(ready, {
		"hip": v(0.03, 0.44, -0.12), "hip_rot": v(12, -10, 0), "trunk": v(26, 0, 4), "look": v(30, 0, 0),
		"foot_l": v(-0.20, 0, 0.28), "step_l": v(0, 10, 0), "knee_l": v(-0.3, 0.4, 1), "foot_r": v(0.18, 0.02, -0.52), "step_r": v(56, -10, 0), "knee_r": v(0.5, -0.6, 1),
		"hand_r": v(0.06, -0.49, 0.18), "aim_r": v(0.1, -0.5, 1), "face_r": v(0, -1, 0.3), "elbow_r": v(1, 0, 0), "grip_r": &"palm",
		"hand_l": v(-0.02, -0.28, 0.32), "aim_l": v(0.5, -0.5, 0.7), "face_l": v(0, -1, 0), "elbow_l": v(-1, -0.3, 0.2), "grip_l": &"loose", "expression": &"pain",
	})
	var rise: RigPose = p(knee, {"hip": v(0.03, 0.465, -0.12), "trunk": v(21, 0, 4), "look": v(22, 0, 0)})
	return RigClip.timed(&"lose", 160.0).key(0, sway).key(24, knee, FLOW).key(44, rise, SLOW).key(66, knee, SLOW).key(90, rise, SLOW).key(114, knee, SLOW).key(138, rise, SLOW).key(160, knee, SLOW)
