class_name ClipSet
extends RefCounted
## Helpers shared by the clip files, and the clips every trade has in common.
## Poses are written in the space RigPose describes: x right, y up, z forward.

const HOLD := RigClip.Ease.HOLD
const SNAP := RigClip.Ease.SNAP
const SLOW := RigClip.Ease.SLOW
const LINEAR := RigClip.Ease.LINEAR
const DROP := RigClip.Ease.DROP


static func v(x: float, y: float, z: float) -> Vector3:
	return Vector3(x, y, z)


static func p(base: RigPose, changes: Dictionary = {}) -> RigPose:
	return RigPose.make(changes, base)


## How a trade carries itself when it runs.
static func run(ready: RigPose, lean: float, width: float, drop: float, bounce: float, grip: StringName,
		swing: float = 1.0) -> RigClip:
	var contact: RigPose = p(null, {
		"hip": v(0, 0.84 - drop, 0), "hip_rot": v(lean * 0.6, 10, 0), "trunk": v(lean, -24, 0), "look": v(4, 0, 0),
		"foot_r": v(width, 0.02, 0.44), "step_r": v(-22, -4, 0), "foot_l": v(-width, 0.10, -0.50), "step_l": v(58, 4, 0),
		"hand_l": v(0.08, -0.22, 0.30 * swing), "elbow_l": v(-0.5, -0.7, -0.6),
		"hand_r": v(0.06, -0.30, -0.28 * swing), "elbow_r": v(0.5, 0.1, -1.0),
		"grip_l": grip, "grip_r": grip, "expression": ready.expression,
	})
	var down: RigPose = p(contact, {
		"hip": v(0, 0.78 - drop - bounce, 0), "hip_rot": v(lean * 0.7, 5, 0), "trunk": v(lean * 1.15, -12, 0),
		"foot_r": v(width, 0.0, 0.14), "step_r": v(0, -4, 0), "foot_l": v(-width, 0.34, -0.40), "step_l": v(85, 4, 0),
		"hand_l": v(0.05, -0.30, 0.16 * swing), "hand_r": v(0.06, -0.34, -0.14 * swing),
	})
	var passing: RigPose = p(contact, {
		"hip": v(0, 0.86 - drop, 0), "hip_rot": v(lean * 0.6, -3, 0), "trunk": v(lean, 6, 0),
		"foot_r": v(width, 0.0, -0.14), "step_r": v(12, -4, 0), "foot_l": v(-width, 0.26, 0.08), "step_l": v(35, 4, 0),
		"hand_l": v(0.02, -0.40, -0.02), "hand_r": v(0.02, -0.38, 0.06),
	})
	var up: RigPose = p(contact, {
		"hip": v(0, 0.90 - drop + bounce, 0), "hip_rot": v(lean * 0.5, -9, 0), "trunk": v(lean * 0.9, 20, 0),
		"foot_r": v(width, 0.05, -0.44), "step_r": v(62, -4, 0), "foot_l": v(-width, 0.24, 0.36), "step_l": v(-12, 4, 0),
		"hand_l": v(0.06, -0.30, -0.24 * swing), "elbow_l": v(-0.5, 0.1, -1.0),
		"hand_r": v(-0.08, -0.22, 0.28 * swing), "elbow_r": v(0.5, -0.7, -0.6),
	})
	var c: RigClip = RigClip.timed(&"run", 40.0, true)
	var seq: Array[RigPose] = [contact, down, passing, up]
	for i: int in 4:
		c.key(i * 5.0, seq[i], LINEAR)
		c.key(20.0 + i * 5.0, seq[i].mirrored(), LINEAR)
	c.event(5.0, &"step", {"bone": &"foot_r"})
	c.event(25.0, &"step", {"bone": &"foot_l"})
	return c


## Reactions are the same drawings for every trade, wearing its own face.
static func reactions(ready: RigPose) -> Dictionary[StringName, RigClip]:
	var out: Dictionary[StringName, RigClip] = {}
	var flinch: RigPose = p(ready, {
		"hip": v(0, 0.80, -0.10), "hip_rot": v(-14, 12, 0), "trunk": v(-22, 18, 6), "look": v(-16, 28, 8),
		"hand_l": v(-0.20, -0.10, 0.22), "hand_r": v(0.26, -0.20, 0.10), "elbow_l": v(-1, -0.2, 0), "elbow_r": v(1, -0.4, -0.2),
		"foot_l": v(-0.20, 0, 0.16), "foot_r": v(0.22, 0.06, -0.34), "step_r": v(30, -40, 0),
		"grip_l": &"loose", "grip_r": &"loose", "expression": &"pain", "squash": 0.96,
	})
	var reel: RigPose = p(flinch, {
		"hip": v(0, 0.78, -0.16), "hip_rot": v(-6, 6, 0), "trunk": v(-8, 8, 2), "look": v(4, 10, 0),
		"hand_l": v(-0.10, -0.28, 0.18), "hand_r": v(0.14, -0.32, 0.12), "foot_r": v(0.24, 0, -0.36), "step_r": v(0, -50, 0),
		"squash": 1.0,
	})
	out[&"hit"] = RigClip.timed(&"hit", 30.0).key(0, flinch).key(10, reel, SLOW).key(30, ready, SLOW)

	var fold: RigPose = p(ready, {
		"hip": v(0, 0.70, -0.20), "hip_rot": v(22, -8, 0), "trunk": v(38, -10, 0), "look": v(30, -6, 0),
		"hand_l": v(0.14, -0.30, 0.22), "hand_r": v(-0.12, -0.28, 0.24), "elbow_l": v(-1, -0.3, -0.2), "elbow_r": v(1, -0.3, -0.2),
		"foot_l": v(-0.24, 0, 0.10), "foot_r": v(0.24, 0.10, -0.40), "step_r": v(40, -30, 0),
		"grip_l": &"loose", "grip_r": &"loose", "expression": &"pain", "squash": 0.93,
	})
	var stagger: RigPose = p(fold, {
		"hip": v(0.06, 0.74, -0.30), "hip_rot": v(-10, 16, 4), "trunk": v(-20, 24, 8), "look": v(-24, 20, 10),
		"hand_l": v(-0.30, 0.02, 0.10), "hand_r": v(0.34, -0.12, -0.04), "foot_r": v(0.28, 0, -0.46), "step_r": v(0, -55, 0),
		"foot_l": v(-0.20, 0.08, -0.04), "step_l": v(20, 10, 0), "squash": 1.0,
	})
	out[&"hit_heavy"] = RigClip.timed(&"hit_heavy", 44.0).key(0, fold).key(10, stagger, SNAP).key(26, reel, SLOW).key(44, ready, SLOW)

	# Off the ground: arched, limbs trailing. Two drawings that flutter.
	var flung_a: RigPose = p(null, {
		"hip": v(0, 0.95, 0), "hip_rot": v(-48, 0, 8), "trunk": v(-26, 10, 0), "look": v(-30, 0, 0),
		"hand_l": v(-0.28, 0.26, 0.34), "hand_r": v(0.30, 0.16, 0.38), "elbow_l": v(-1, 0.4, 0), "elbow_r": v(1, 0.2, 0),
		"foot_l": v(-0.16, 0.62, 0.58), "step_l": v(-30, 10, 0), "foot_r": v(0.20, 0.44, 0.62), "step_r": v(-10, -10, 0),
		"knee_l": v(-0.2, 1, 0.4), "knee_r": v(0.2, 1, 0.4), "expression": &"pain",
	})
	var flung_b: RigPose = p(flung_a, {
		"hip_rot": v(-56, 0, -6), "hand_l": v(-0.32, 0.16, 0.38), "hand_r": v(0.26, 0.28, 0.32),
		"foot_l": v(-0.18, 0.48, 0.62), "foot_r": v(0.18, 0.60, 0.56),
	})
	out[&"flung"] = RigClip.timed(&"flung", 20.0, true).key(0, flung_a, HOLD).key(10, flung_b, HOLD)

	# Knocked out: thrown back, lands flat, one bounce, still.
	var tip: RigPose = p(flung_a, {"hip": v(0, 0.62, -0.30), "hip_rot": v(-66, 0, 4), "foot_l": v(-0.18, 0.30, 0.40), "foot_r": v(0.20, 0.12, 0.44)})
	var land: RigPose = p(null, {
		"hip": v(0, 0.12, -0.62), "hip_rot": v(-84, 0, 0), "trunk": v(-10, 0, 0), "look": v(-70, 0, 0),
		"hand_l": v(-0.34, 0.30, -0.10), "hand_r": v(0.36, 0.26, -0.06), "elbow_l": v(-1, 0.2, 0), "elbow_r": v(1, 0.2, 0),
		"foot_l": v(-0.20, 0.40, 0.10), "step_l": v(-60, 20, 0), "foot_r": v(0.22, 0.30, 0.16), "step_r": v(-50, -20, 0),
		"knee_l": v(-0.2, 1, 0.2), "knee_r": v(0.2, 1, 0.2), "expression": &"pain", "squash": 0.9,
	})
	var bounce: RigPose = p(land, {"hip": v(0, 0.24, -0.74), "hip_rot": v(-78, 0, 0), "foot_l": v(-0.22, 0.34, 0.14), "foot_r": v(0.24, 0.40, 0.12), "squash": 1.04})
	var flat: RigPose = p(land, {
		"hip": v(0, 0.115, -0.80), "hip_rot": v(-88, 0, 0), "trunk": v(-2, 0, 4), "look": v(-80, 30, 0),
		"hand_l": v(-0.44, 0.0, -0.06), "hand_r": v(0.40, 0.0, 0.14), "aim_l": v(-1, 0, 0.2), "aim_r": v(1, 0, -0.4),
		"face_l": v(0, 1, 0), "face_r": v(0, 1, 0), "elbow_l": v(-1, -0.2, 0.4), "elbow_r": v(1, -0.2, 0.4),
		"foot_l": v(-0.26, 0.085, 0.02), "step_l": v(-78, 30, 0), "foot_r": v(0.20, 0.085, 0.06), "step_r": v(-78, -24, 0),
		"knee_l": v(-0.4, 1, 0), "knee_r": v(0.3, 1, 0), "expression": &"out", "squash": 1.0,
		"grip_l": &"loose", "grip_r": &"loose",
	})
	out[&"knockdown"] = RigClip.timed(&"knockdown", 60.0).key(0, flung_a).key(10, tip, LINEAR).key(20, land, DROP) \
		.key(25, bounce, SNAP).key(35, flat, DROP).event(20, &"thud").event(35, &"dust", {"bone": &"hips", "size": 1.2})
	return out
