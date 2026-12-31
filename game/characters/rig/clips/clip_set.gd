class_name ClipSet
extends RefCounted
## Helpers shared by the clip files, and the clips every trade has in common.
## Poses are written in the space RigPose describes: x right, y up, z forward.

const FLOW := RigClip.Ease.FLOW
const SNAP := RigClip.Ease.SNAP
const SLOW := RigClip.Ease.SLOW
const HIT := RigClip.Ease.HIT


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
		c.key(i * 5.0, seq[i], FLOW)
		c.key(20.0 + i * 5.0, seq[i].mirrored(), FLOW)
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
		"grip_l": &"loose", "grip_r": &"loose", "expression": &"pain",
	})
	var reel: RigPose = p(flinch, {
		"hip": v(0, 0.78, -0.16), "hip_rot": v(-6, 6, 0), "trunk": v(-8, 8, 2), "look": v(4, 10, 0),
		"hand_l": v(-0.10, -0.28, 0.18), "hand_r": v(0.14, -0.32, 0.12), "foot_r": v(0.24, 0, -0.36), "step_r": v(0, -50, 0),

	})
	out[&"hit"] = RigClip.timed(&"hit", 30.0).key(0, flinch).key(10, reel, FLOW).key(30, ready, FLOW)

	var fold: RigPose = p(ready, {
		"hip": v(0, 0.70, -0.20), "hip_rot": v(22, -8, 0), "trunk": v(38, -10, 0), "look": v(30, -6, 0),
		"hand_l": v(0.14, -0.30, 0.22), "hand_r": v(-0.12, -0.28, 0.24), "elbow_l": v(-1, -0.3, -0.2), "elbow_r": v(1, -0.3, -0.2),
		"foot_l": v(-0.24, 0, 0.10), "foot_r": v(0.24, 0.10, -0.40), "step_r": v(40, -30, 0),
		"grip_l": &"loose", "grip_r": &"loose", "expression": &"pain",
	})
	var stagger: RigPose = p(fold, {
		"hip": v(0.06, 0.74, -0.30), "hip_rot": v(-10, 16, 4), "trunk": v(-20, 24, 8), "look": v(-24, 20, 10),
		"hand_l": v(-0.30, 0.02, 0.10), "hand_r": v(0.34, -0.12, -0.04), "foot_r": v(0.28, 0, -0.46), "step_r": v(0, -55, 0),
		"foot_l": v(-0.20, 0.08, -0.04), "step_l": v(20, 10, 0),
	})
	out[&"hit_heavy"] = RigClip.timed(&"hit_heavy", 44.0).key(0, fold).key(10, stagger, SNAP).key(26, reel, FLOW).key(44, ready, FLOW)

	# Struck from behind: the chest is driven ahead of the head and the arms,
	# then all of it goes forwards and a foot has to come after to catch it.
	var arch: RigPose = p(ready, {
		"hip": v(0, 0.80, 0.14), "hip_rot": v(-12, 6, 0), "trunk": v(-22, 8, 0), "look": v(-20, 10, 4),
		"hand_l": v(-0.34, 0.04, -0.16), "hand_r": v(0.36, -0.02, -0.18), "elbow_l": v(-0.6, 0.2, -1), "elbow_r": v(0.6, 0.2, -1),
		"foot_l": v(-0.20, 0, 0.10), "step_l": v(18, 8, 0), "foot_r": v(0.20, 0.08, -0.30), "step_r": v(48, -14, 0),
		"aim_l": v(0, 0, 0), "aim_r": v(0, 0, 0), "face_l": v(0, 0, 0), "face_r": v(0, 0, 0),
		"grip_l": &"loose", "grip_r": &"loose", "expression": &"pain",
	})
	var catch_up: RigPose = p(arch, {
		"hip": v(0.03, 0.68, 0.22), "hip_rot": v(20, 14, 0), "trunk": v(26, 10, 0), "look": v(10, -6, 0),
		"hand_l": v(-0.20, -0.16, 0.28), "hand_r": v(0.22, -0.26, 0.16), "elbow_l": v(-1, -0.2, -0.2), "elbow_r": v(1, -0.2, -0.3),
		"foot_l": v(-0.20, 0.02, -0.10), "step_l": v(34, 10, 0), "foot_r": v(0.22, 0, 0.44), "step_r": v(0, -10, 0), "expression": &"grit",
	})
	out[&"hit_back"] = RigClip.timed(&"hit_back", 32.0).key(0, arch).key(11, catch_up, FLOW).key(32, ready, FLOW) \
		.event(11, &"dust", {"bone": &"foot_r", "size": 0.5})

	# Thrown off the ground: folded over the blow, then arched over the top
	# with the limbs trailing, then the legs swing under and reach for the
	# floor. FighterRig plays it by how fast the fighter is still rising.
	var flung_a: RigPose = p(null, {
		"hip": v(0, 0.95, 0), "hip_rot": v(-48, 0, 8), "trunk": v(-26, 10, 0), "look": v(-30, 0, 0),
		"hand_l": v(-0.28, 0.26, 0.34), "hand_r": v(0.30, 0.16, 0.38), "elbow_l": v(-1, 0.4, 0), "elbow_r": v(1, 0.2, 0),
		"foot_l": v(-0.16, 0.62, 0.58), "step_l": v(-30, 10, 0), "foot_r": v(0.20, 0.44, 0.62), "step_r": v(-10, -10, 0),
		"knee_l": v(-0.2, 1, 0.4), "knee_r": v(0.2, 1, 0.4), "expression": &"pain",
	})
	var folded: RigPose = p(flung_a, {
		"hip_rot": v(18, -10, 6), "trunk": v(34, -8, 0), "look": v(24, 0, 0), "hand_l": v(-0.06, -0.10, 0.44), "hand_r": v(0.08, -0.16, 0.42),
		"foot_l": v(-0.18, 0.30, 0.44), "foot_r": v(0.20, 0.22, 0.34), "elbow_l": v(-1, -0.2, 0), "elbow_r": v(1, -0.3, 0),
	})
	var over: RigPose = p(flung_a, {
		"hip_rot": v(-52, 6, -4), "trunk": v(-20, 14, 0), "hand_l": v(-0.40, 0.18, 0.16), "hand_r": v(0.42, 0.20, 0.10),
		"foot_l": v(-0.22, 0.66, 0.40), "foot_r": v(0.22, 0.56, 0.56),
	})
	var under: RigPose = p(flung_a, {
		"hip": v(0, 0.84, 0), "hip_rot": v(4, 14, 0), "trunk": v(22, 10, 0), "look": v(16, 0, 0),
		"hand_l": v(-0.40, 0.10, 0.12), "hand_r": v(0.42, 0.04, 0.04), "elbow_l": v(-1, -0.3, -0.4), "elbow_r": v(1, -0.3, -0.4),
		"foot_l": v(-0.30, 0.10, 0.24), "step_l": v(24, 12, 0), "foot_r": v(0.32, 0.04, -0.14), "step_r": v(30, -28, 0), "expression": &"grit",
	})
	out[&"flung"] = RigClip.timed(&"flung", 33.0).key(0, folded).key(9, flung_a).key(18, over).key(33, under).within(3.0)

	# Down on the feet again: a deep crouch, one hand to the floor, and up.
	var crouch: RigPose = p(ready, {
		"hip": v(0, 0.42, -0.02), "hip_rot": v(24, 12, 0), "trunk": v(34, 10, 0), "look": v(-6, 0, 0),
		"foot_l": v(-0.36, 0, 0.30), "foot_r": v(0.36, 0, -0.30), "step_r": v(26, -46, 0),
		"hand_l": v(-0.04, -0.49, 0.14), "aim_l": v(-0.3, -1, 0.3), "elbow_l": v(-1, 0, -0.2),
		"hand_r": v(0.34, -0.10, -0.24), "elbow_r": v(1, 0.2, -0.6), "grip_l": &"palm", "expression": &"grit",
	})
	out[&"land"] = RigClip.timed(&"land", 20.0).key(0, crouch, SLOW).key(7, p(crouch, {"hip": v(0, 0.40, 0.0), "trunk": v(37, 10, 0)})).key(20, ready, FLOW).within(7.0) \
		.event(1, &"dust", {"bone": &"foot_l", "size": 0.9}).event(1, &"dust", {"bone": &"foot_r", "size": 0.7})

	# Coming down from a big throw nobody gets their feet under them: laid back
	# with the arms and legs trailing up behind the fall...
	var laid: RigPose = p(flung_a, {
		"hip": v(0, 0.36, 0.06), "hip_rot": v(-70, 6, -4), "trunk": v(4, 8, 0), "look": v(-38, 0, 0),
		"hand_l": v(-0.34, 0.30, 0.24), "hand_r": v(0.36, 0.24, 0.28), "elbow_l": v(-1, 0.3, 0), "elbow_r": v(1, 0.2, 0),
		"foot_l": v(-0.20, 0.72, 0.52), "step_l": v(-24, 14, 0), "foot_r": v(0.20, 0.50, 0.66), "step_r": v(-14, -14, 0),
		"knee_l": v(-0.3, 1, 0.3), "knee_r": v(0.3, 1, 0.3),
	})
	out[&"flung_down"] = RigClip.timed(&"flung_down", 33.0).key(0, folded).key(9, flung_a).key(19, over).key(33, laid).within(3.0)

	# ...flat on the back with both arms slapping the floor, the legs thrown
	# over by the fall, then swung down again, and up behind a planted hand
	# with one leg drawn through underneath. Free to move from DOWN on.
	var slap: RigPose = p(null, {
		"hip": v(0, 0.125, 0.06), "hip_rot": v(-86, 4, 0), "trunk": v(2, 0, 0), "look": v(-60, 0, 0),
		"hand_l": v(-0.42, 0.02, 0.10), "hand_r": v(0.42, 0.02, 0.12), "aim_l": v(-1, 0, 0.5), "aim_r": v(1, 0, 0.5),
		"face_l": v(0, -1, 0), "face_r": v(0, -1, 0), "elbow_l": v(-0.6, 0.6, 0.2), "elbow_r": v(0.6, 0.6, 0.2),
		"foot_l": v(-0.18, 0.74, 0.48), "step_l": v(-30, 14, 0), "foot_r": v(0.20, 0.58, 0.60), "step_r": v(-20, -14, 0),
		"knee_l": v(-0.3, 1, 0.1), "knee_r": v(0.3, 1, 0.1), "expression": &"pain", "grip_l": &"palm", "grip_r": &"palm",
	})
	var over_top: RigPose = p(slap, {
		"hip": v(0, 0.235, 0.00), "hip_rot": v(-102, 6, 0), "trunk": v(34, 0, 0), "look": v(-40, 0, 0),
		"foot_l": v(-0.16, 0.92, 0.10), "foot_r": v(0.18, 0.86, 0.24), "step_l": v(-20, 14, 0), "step_r": v(-10, -14, 0),
	})
	var sat: RigPose = p(slap, {
		"hip": v(0.03, 0.150, -0.02), "hip_rot": v(-34, 16, 8), "trunk": v(28, 6, -4), "look": v(-2, 0, 0),
		"hand_l": v(-0.06, -0.06, 0.42), "aim_l": v(0.1, 0.5, 1), "face_l": v(0.4, -0.2, 0.9), "elbow_l": v(-1, -0.4, 0),
		"hand_r": v(0.24, -0.40, -0.20), "aim_r": v(0.7, -0.3, -0.7), "face_r": v(0, -1, 0), "elbow_r": v(0.7, 0.2, -0.8),
		"foot_l": v(-0.24, 0.02, 0.46), "step_l": v(-6, 12, 0), "foot_r": v(0.30, 0.10, 0.34), "step_r": v(24, -40, 0),
		"knee_l": v(-0.3, 1, 0.2), "knee_r": v(0.9, 0.8, 0.2), "expression": &"grit",
	})
	var post: RigPose = p(sat, {
		"hip": v(0.04, 0.40, 0.00), "hip_rot": v(16, 10, 6), "trunk": v(30, 4, -6), "look": v(2, 0, 0),
		"hand_l": v(-0.08, -0.12, 0.40), "hand_r": v(0.24, -0.47, -0.04), "aim_r": v(0.7, -0.7, -0.2),
		"foot_l": v(-0.28, 0, 0.34), "step_l": v(0, 10, 0), "foot_r": v(0.26, 0.07, -0.16), "step_r": v(44, -40, 0),
		"knee_l": v(-0.3, 0.4, 1), "knee_r": v(0.8, 0.2, 0.8),
	})
	out[&"crash"] = RigClip.timed(&"crash", 30.0).key(0, slap, HIT).key(6, over_top, FLOW).key(14, sat, FLOW).key(20, post, FLOW).key(30, ready, FLOW) \
		.within(2.0).with_legs() \
		.event(1, &"thud", {"size": 0.6}).event(19, &"dust", {"bone": &"foot_r", "size": 0.4})

	# Knocked out: thrown back, lands flat, one bounce, still.
	var tip: RigPose = p(flung_a, {"hip": v(0, 0.62, -0.30), "hip_rot": v(-66, 0, 4), "foot_l": v(-0.18, 0.30, 0.40), "foot_r": v(0.20, 0.12, 0.44)})
	var land: RigPose = p(null, {
		"hip": v(0, 0.12, -0.62), "hip_rot": v(-84, 0, 0), "trunk": v(-10, 0, 0), "look": v(-70, 0, 0),
		"hand_l": v(-0.34, 0.30, -0.10), "hand_r": v(0.36, 0.26, -0.06), "elbow_l": v(-1, 0.2, 0), "elbow_r": v(1, 0.2, 0),
		"foot_l": v(-0.20, 0.40, 0.10), "step_l": v(-60, 20, 0), "foot_r": v(0.22, 0.30, 0.16), "step_r": v(-50, -20, 0),
		"knee_l": v(-0.2, 1, 0.2), "knee_r": v(0.2, 1, 0.2), "expression": &"pain",
	})
	var bounce: RigPose = p(land, {"hip": v(0, 0.24, -0.74), "hip_rot": v(-78, 0, 0), "foot_l": v(-0.22, 0.34, 0.14), "foot_r": v(0.24, 0.40, 0.12)})
	var flat: RigPose = p(land, {
		"hip": v(0, 0.115, -0.80), "hip_rot": v(-88, 0, 0), "trunk": v(-2, 0, 4), "look": v(-80, 30, 0),
		"hand_l": v(-0.44, 0.0, -0.06), "hand_r": v(0.40, 0.0, 0.14), "aim_l": v(-1, 0, 0.2), "aim_r": v(1, 0, -0.4),
		"face_l": v(0, 1, 0), "face_r": v(0, 1, 0), "elbow_l": v(-1, -0.2, 0.4), "elbow_r": v(1, -0.2, 0.4),
		"foot_l": v(-0.26, 0.085, 0.02), "step_l": v(-78, 30, 0), "foot_r": v(0.20, 0.085, 0.06), "step_r": v(-78, -24, 0),
		"knee_l": v(-0.4, 1, 0), "knee_r": v(0.3, 1, 0), "expression": &"out",
		"grip_l": &"loose", "grip_r": &"loose",
	})
	out[&"knockdown"] = RigClip.timed(&"knockdown", 60.0).key(0, flung_a).key(10, tip, FLOW).key(20, land, HIT) \
		.key(25, bounce, SNAP).key(35, flat, HIT).event(20, &"thud").event(35, &"dust", {"bone": &"hips", "size": 1.2})

	# The same end for someone who was thrown high first and falls into it.
	var hop: RigPose = p(slap, {
		"hip": v(0, 0.25, 0.03), "hip_rot": v(-79, 2, 0), "trunk": v(-8, 0, 0), "look": v(-66, 0, 0),
		"hand_l": v(-0.34, 0.16, 0.06), "hand_r": v(0.34, 0.14, 0.08), "foot_l": v(-0.20, 0.44, 0.76), "foot_r": v(0.22, 0.36, 0.82),
	})
	out[&"down"] = RigClip.timed(&"down", 40.0).key(0, slap, HIT).key(6, hop, SNAP) \
		.key(17, p(flat, {"hip": v(0, 0.115, 0.0), "foot_l": v(-0.26, 0.085, 0.80), "foot_r": v(0.20, 0.085, 0.84)}), HIT) \
		.within(2.0).with_legs().event(1, &"thud", {"size": 0.7}).event(17, &"dust", {"bone": &"hips", "size": 0.5})
	return out
