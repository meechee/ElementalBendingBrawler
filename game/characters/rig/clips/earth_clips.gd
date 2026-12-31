class_name EarthClips
extends ClipSet
## The Stonewright. Body mechanics from Hung Gar: low, rooted stances, the
## horse stance above all, and power sent down into the ground before it goes
## out through both hands. The open palms, one a little ahead of the other,
## and the long bow stance every push ends in are Mitch's picture of this
## fighter. The choreography is this game's own.


static func ready() -> RigPose:
	# The lowest stance of the four: a wide horse turned a little side-on,
	# both palms out at chest height, the lead one farther.
	return p(null, {
		"hip": v(0, 0.55, -0.01), "hip_rot": v(6, -30, 0), "trunk": v(7, 14, 0), "look": v(4, 0, 0),
		"foot_l": v(-0.37, 0, 0.37), "step_l": v(0, 6, 0), "knee_l": v(-0.6, 0, 1),
		"foot_r": v(0.42, 0, -0.32), "step_r": v(0, -58, 0), "knee_r": v(1, 0, 0.35),
		"hand_l": v(0.03, -0.05, 0.42), "elbow_l": v(-0.7, -1, 0), "aim_l": v(0.12, 1, 0.25), "face_l": v(0.05, 0, 1),
		"hand_r": v(-0.08, -0.13, 0.30), "elbow_r": v(0.8, -0.8, -0.2), "aim_r": v(-0.15, 1, 0.25), "face_r": v(-0.05, 0, 1),
		"grip_l": &"palm", "grip_r": &"palm", "expression": &"fierce",
	})


static func build() -> Dictionary[StringName, RigClip]:
	var r: RigPose = ready()
	var c: Dictionary[StringName, RigClip] = reactions(r)
	# One slow breath. The weight sinks back and both palms are drawn in,
	# then it comes forward and they press out again, one after the other.
	c[&"idle"] = RigClip.timed(&"idle", 132.0, true).key(0, r) \
		.key(38, p(r, {"hip": v(0.01, 0.525, -0.05), "hip_rot": v(5, -32, 0), "trunk": v(4, 16, 0),
			"hand_l": v(0.02, -0.09, 0.36), "hand_r": v(-0.07, -0.18, 0.23)})) \
		.key(76, p(r, {"hip": v(-0.01, 0.535, 0.02), "hip_rot": v(7, -29, 0), "trunk": v(9, 12, 0),
			"hand_l": v(0.03, -0.06, 0.41), "hand_r": v(-0.09, -0.11, 0.33)})) \
		.key(104, p(r, {"hip": v(-0.01, 0.55, 0.01), "hand_l": v(0.03, -0.035, 0.44), "hand_r": v(-0.09, -0.11, 0.32)}))
	c[&"run"] = _tread(r)

	# Guard, Terrace: a stamp, and both palms push a wall up out of the
	# floor in front of the face. Square on and as low as it goes.
	var lift: RigPose = p(r, {"hip": v(0.04, 0.72, -0.05), "hip_rot": v(0, -10, 0), "trunk": v(4, 2, 0), "foot_l": v(-0.34, 0.20, 0.28), "step_l": v(-16, 10, 0),
		"hand_l": v(0.02, -0.34, 0.22), "hand_r": v(-0.02, -0.34, 0.22), "aim_l": v(0.5, 0, 1), "aim_r": v(-0.5, 0, 1), "face_l": v(0, 1, 0.2), "face_r": v(0, 1, 0.2),
		"elbow_l": v(-1, 0, -0.4), "elbow_r": v(1, 0, -0.4), "expression": &"grit"})
	var wall: RigPose = p(r, {
		"hip": v(0, 0.49, 0.0), "hip_rot": v(4, 0, 0), "trunk": v(8, 0, 0), "look": v(8, 0, 0),
		"foot_l": v(-0.50, 0, 0.10), "step_l": v(0, 34, 0), "knee_l": v(-1, 0, 0.7), "foot_r": v(0.50, 0, -0.02), "step_r": v(0, -34, 0), "knee_r": v(1, 0, 0.7),
		"hand_l": v(0.03, 0.10, 0.34), "aim_l": v(0.2, 1, 0.1), "face_l": v(0.05, 0.05, 1), "elbow_l": v(-1, -0.5, 0),
		"hand_r": v(-0.03, 0.10, 0.34), "aim_r": v(-0.2, 1, 0.1), "face_r": v(-0.05, 0.05, 1), "elbow_r": v(1, -0.5, 0),
		"expression": &"grit",
	})
	c[&"guard"] = RigClip.timed(&"guard", 15.0).key(0, lift).key(5, wall, HIT).key(10, wall, FLOW).event(5, &"dust", {"bone": &"foot_l", "size": 0.7})

	# Mobility, Ground Swell: drop low and ride it, lead foot sliding.
	var crouch: RigPose = p(r, {"hip": v(0, 0.46, -0.10), "trunk": v(30, 10, 0), "hand_l": v(-0.04, -0.34, 0.24), "hand_r": v(0.10, -0.30, -0.20), "expression": &"grit"})
	var slide: RigPose = p(r, {
		"hip": v(0, 0.40, 0.0), "hip_rot": v(6, -52, 0), "trunk": v(20, 14, 0), "look": v(4, 0, 0),
		"foot_l": v(-0.14, 0, 0.74), "step_l": v(-10, -10, 0), "knee_l": v(-0.3, 1, 0.8), "foot_r": v(0.30, 0, -0.30), "step_r": v(42, -70, 0), "knee_r": v(1, 0.3, 0.4),
		"hand_l": v(-0.06, -0.24, 0.42), "aim_l": v(0, -0.2, 1), "face_l": v(0, -1, 0), "elbow_l": v(-1, 0.0, -0.2),
		"hand_r": v(0.24, 0.02, -0.38), "aim_r": v(0.5, 0.1, -1), "face_r": v(0, -1, 0), "elbow_r": v(0.6, -0.8, -0.4),
		"grip_l": &"palm", "grip_r": &"palm",
	})
	# Nobody stands still on a moving floor: the weight rolls over the lead
	# knee, and the rear hand comes through low, as if skimming the stone.
	var carve: RigPose = p(slide, {
		"hip": v(0.0, 0.41, 0.09), "hip_rot": v(9, -34, 0), "trunk": v(27, 0, 6), "foot_l": v(-0.16, 0, 0.66), "foot_r": v(0.32, 0, -0.40), "step_r": v(50, -62, 0),
		"hand_l": v(-0.20, -0.10, 0.40), "aim_l": v(-0.3, 0.2, 1), "face_l": v(0.2, -1, 0.2), "elbow_l": v(-1, -0.4, 0),
		"hand_r": v(0.22, -0.48, 0.12), "aim_r": v(0.1, -0.5, 1), "face_r": v(-0.4, -1, 0.2), "elbow_r": v(1, 0.1, -0.5),
	})
	var rise: RigPose = p(r, {
		"hip": v(0.0, 0.49, 0.05), "hip_rot": v(8, -24, 0), "trunk": v(16, 2, 2), "foot_l": v(-0.28, 0, 0.50), "foot_r": v(0.38, 0, -0.36), "step_r": v(18, -60, 0),
		"hand_l": v(-0.04, -0.04, 0.30), "aim_l": v(0, 0.8, 0.6), "face_l": v(0.2, -0.3, 1),
		"hand_r": v(0.02, -0.24, 0.40), "aim_r": v(0, 0.5, 0.9), "face_r": v(-0.1, -0.5, 1), "elbow_r": v(1, -0.5, -0.2),
	})
	c[&"dash"] = RigClip.timed(&"dash", 22.0).key(0, crouch).key(5, slide, FLOW).key(11, carve, FLOW).key(16, rise, FLOW).key(22, r, FLOW) \
		.event(2, &"swell")

	_light(c, r)
	_heavy(c, r)
	_special(c, r)
	_signature(c, r)
	EarthScenes.add(c, r)
	return c


## A mason's walk to work, hurried: hips level and low, knees out, flat feet,
## the elbows wide. The head never bobs.
static func _tread(r: RigPose) -> RigClip:
	var contact: RigPose = p(null, {
		"hip": v(-0.02, 0.73, 0), "hip_rot": v(12, 16, 0), "trunk": v(14, -34, 0), "look": v(2, 0, 0),
		"foot_r": v(0.22, 0.03, 0.52), "step_r": v(-20, -10, 0), "knee_r": v(0.5, 0, 1),
		"foot_l": v(-0.22, 0.05, -0.52), "step_l": v(48, 14, 0), "knee_l": v(-0.5, 0, 1),
		"hand_l": v(-0.02, -0.16, 0.36), "elbow_l": v(-1, -0.5, -0.1), "aim_l": v(0.3, 0.5, 1), "face_l": v(1, 0, 0),
		"hand_r": v(0.16, -0.26, -0.28), "elbow_r": v(1, 0.3, -0.6), "aim_r": v(0, -0.6, 1), "face_r": v(-1, 0, 0),
		"grip_l": &"fist", "grip_r": &"fist", "expression": &"grit",
	})
	var down: RigPose = p(contact, {
		"hip": v(0.03, 0.70, 0), "hip_rot": v(14, 8, 0), "trunk": v(16, -16, 0),
		"foot_r": v(0.24, 0, 0.22), "step_r": v(0, -12, 0), "foot_l": v(-0.24, 0.26, -0.40), "step_l": v(70, 14, 0),
		"hand_l": v(-0.06, -0.24, 0.26), "hand_r": v(0.14, -0.30, -0.12),
	})
	var passing: RigPose = p(contact, {
		"hip": v(0.05, 0.72, 0), "hip_rot": v(13, -4, 0), "trunk": v(15, 8, 0),
		"foot_r": v(0.24, 0, -0.12), "step_r": v(6, -12, 0), "foot_l": v(-0.26, 0.24, 0.10), "step_l": v(18, 14, 0),
		"hand_l": v(-0.12, -0.32, 0.06), "hand_r": v(0.10, -0.30, 0.10), "elbow_l": v(-1, 0, -0.6), "elbow_r": v(1, 0, -0.4),
	})
	var reach: RigPose = p(contact, {
		"hip": v(0.03, 0.74, 0), "hip_rot": v(12, -14, 0), "trunk": v(14, 28, 0),
		"foot_r": v(0.23, 0.02, -0.42), "step_r": v(34, -12, 0), "foot_l": v(-0.24, 0.16, 0.44), "step_l": v(-14, 12, 0),
		"hand_l": v(-0.16, -0.28, -0.22), "elbow_l": v(-1, 0.3, -0.6), "hand_r": v(0.02, -0.18, 0.32), "elbow_r": v(1, -0.5, -0.1),
	})
	var c: RigClip = RigClip.timed(&"run", 40.0, true)
	var seq: Array[RigPose] = [contact, down, passing, reach]
	for i: int in 4:
		c.key(i * 5.0, seq[i], FLOW)
		c.key(20.0 + i * 5.0, seq[i].mirrored(), FLOW)
	return c.event(5.0, &"step", {"bone": &"foot_r"}).event(25.0, &"step", {"bone": &"foot_l"})


## Light, Mason's Three. A heel stamped beside the body pops a cobble out of
## the floor and an open palm on the same side drives it off: the lead hand,
## then the rear one with the hips thrown square behind it, then both at once
## out of the long bow stance. One hand is always drawing back as the other
## goes, so the three are one movement.
static func _light(c: Dictionary[StringName, RigClip], r: RigPose) -> void:
	var tap_up: RigPose = p(r, {"hip": v(0.06, 0.64, -0.08), "hip_rot": v(0, -34, 0), "trunk": v(-2, 22, 0),
		"foot_l": v(-0.34, 0.20, 0.34), "step_l": v(-24, 4, 0),
		"hand_l": v(0.0, -0.14, 0.18), "elbow_l": v(-1, -0.2, -0.6), "aim_l": v(0.4, 1, 0.3), "face_l": v(0.3, 0, 1),
		"hand_r": v(-0.08, -0.04, 0.38), "expression": &"grit"})
	var tap_down: RigPose = p(tap_up, {"hip": v(0.03, 0.49, -0.12), "hip_rot": v(8, -44, 0), "trunk": v(10, 40, 0),
		"foot_l": v(-0.36, 0, 0.44), "step_l": v(0, 4, 0),
		"hand_l": v(-0.06, -0.20, -0.02), "elbow_l": v(-0.8, 0, -1), "aim_l": v(0, 1, 0.5), "face_l": v(0.1, -0.4, 1),
		"hand_r": v(-0.10, 0.0, 0.42)})
	var drive_lead: RigPose = p(r, {
		"hip": v(-0.02, 0.50, 0.22), "hip_rot": v(8, -58, 0), "trunk": v(8, -14, 6), "look": v(2, 4, 0),
		"foot_l": v(-0.26, 0, 0.70), "step_l": v(0, 0, 0), "knee_l": v(-0.4, 0, 1), "foot_r": v(0.34, 0, -0.44), "step_r": v(0, -70, 0), "knee_r": v(1, 0, 0.5),
		"hand_l": v(0.03, 0.0, 0.505), "aim_l": v(0.08, 1, 0.12), "face_l": v(0, 0, 1), "elbow_l": v(-0.8, -0.8, 0),
		"hand_r": v(0.08, -0.24, -0.06), "elbow_r": v(0.8, 0.1, -1), "aim_r": v(-0.2, 0.7, 1), "face_r": v(0, -0.7, 1),
		"expression": &"shout",
	})
	var held: RigPose = p(drive_lead, {"hip": v(-0.02, 0.515, 0.25), "hip_rot": v(8, -50, 0), "hand_l": v(0.04, -0.03, 0.47), "expression": &"fierce"})
	c[&"earth_masons_three"] = RigClip.move(&"earth_masons_three").key(0, tap_up).key(0.5, tap_down, FLOW).key(1, drive_lead, HIT) \
		.key(1.7, held, FLOW).home(r, 0.62) \
		.event(0.5, &"cobble_pop", {"side": -1.0}).event(0.5, &"dust", {"bone": &"foot_l", "size": 0.5}).event(1, &"cobble_trail", {"side": -1.0})

	var tap2_up: RigPose = p(r, {"hip": v(-0.05, 0.62, 0.10), "hip_rot": v(4, -30, 0), "trunk": v(6, -10, 0),
		"foot_l": v(-0.26, 0, 0.70), "step_l": v(0, 0, 0), "foot_r": v(0.38, 0.18, -0.24), "step_r": v(-18, -46, 0),
		"hand_r": v(0.10, -0.16, 0.06), "elbow_r": v(1, -0.1, -0.7), "aim_r": v(-0.3, 1, 0.4), "face_r": v(-0.2, 0, 1),
		"hand_l": v(0.06, -0.04, 0.44), "expression": &"grit"})
	var tap2_down: RigPose = p(tap2_up, {"hip": v(0.03, 0.48, -0.04), "hip_rot": v(8, -56, 0), "trunk": v(10, -30, 0),
		"foot_r": v(0.38, 0, -0.50), "step_r": v(0, -56, 0),
		"hand_r": v(0.10, -0.20, -0.14), "elbow_r": v(0.7, 0.1, -1), "aim_r": v(-0.1, 1, 0.6), "face_r": v(-0.1, -0.5, 1),
		"hand_l": v(0.08, 0.0, 0.46)})
	var drive_rear: RigPose = p(r, {
		"hip": v(0.0, 0.52, 0.30), "hip_rot": v(12, 22, 0), "trunk": v(14, 26, -4), "look": v(0, 0, 0),
		"foot_l": v(-0.26, 0, 0.70), "step_l": v(0, 0, 0), "knee_l": v(-0.4, 0, 1), "foot_r": v(0.34, 0, -0.56), "step_r": v(26, -34, 0), "knee_r": v(0.4, -0.3, 1),
		"hand_r": v(-0.10, 0.0, 0.50), "aim_r": v(-0.08, 1, 0.12), "face_r": v(0, 0, 1), "elbow_r": v(0.8, -0.7, 0),
		"hand_l": v(-0.06, -0.24, -0.04), "aim_l": v(0.2, 0.7, 1), "face_l": v(0, -0.7, 1), "elbow_l": v(-0.8, 0.1, -1),
		"expression": &"shout",
	})
	var held2: RigPose = p(drive_rear, {"hip": v(0, 0.53, 0.33), "hip_rot": v(12, 16, 0), "hand_r": v(-0.10, -0.03, 0.47), "expression": &"fierce"})
	c[&"earth_masons_three:2"] = RigClip.move(&"earth_masons_three:2").key(0, tap2_up).key(0.5, tap2_down, FLOW).key(1, drive_rear, HIT) \
		.key(1.7, held2, FLOW).home(r, 0.62) \
		.event(0.5, &"cobble_pop", {"side": 1.0}).event(0.5, &"dust", {"bone": &"foot_r", "size": 0.5}).event(1, &"cobble_trail", {"side": 1.0})

	# The rear leg comes through: off both feet for a moment, both hands
	# gathered in a circle, down into the long bow stance, and through it.
	var hop: RigPose = p(r, {"hip": v(0, 0.80, 0.04), "hip_rot": v(-2, 6, 0), "trunk": v(-10, 4, 0), "look": v(4, 0, 0),
		"foot_l": v(-0.28, 0.17, 0.02), "step_l": v(30, 20, 0), "foot_r": v(0.26, 0.36, 0.26), "step_r": v(-6, -10, 0), "knee_l": v(-0.6, 0, 1), "knee_r": v(0.5, 0.5, 1),
		"hand_l": v(-0.22, 0.16, 0.22), "hand_r": v(0.22, 0.16, 0.22), "aim_l": v(-0.3, 1, 0.2), "aim_r": v(0.3, 1, 0.2), "face_l": v(0.3, 0, 1), "face_r": v(-0.3, 0, 1),
		"elbow_l": v(-1, -0.4, -0.2), "elbow_r": v(1, -0.4, -0.2), "expression": &"grit"})
	var sit: RigPose = p(hop, {"hip": v(0, 0.47, 0.0), "hip_rot": v(8, 14, 0), "trunk": v(10, 0, 0), "look": v(6, 0, 0),
		"foot_l": v(-0.34, 0, -0.52), "step_l": v(8, 40, 0), "knee_l": v(-0.8, 0, 0.8), "foot_r": v(0.26, 0, 0.72), "step_r": v(0, -8, 0), "knee_r": v(0.5, 0, 1),
		"hand_l": v(-0.05, -0.16, 0.02), "hand_r": v(0.05, -0.16, 0.02), "aim_l": v(0.1, 1, 0.4), "aim_r": v(-0.1, 1, 0.4), "face_l": v(0.1, -0.2, 1), "face_r": v(-0.1, -0.2, 1),
		"elbow_l": v(-1, 0, -1), "elbow_r": v(1, 0, -1)})
	var both: RigPose = p(bow(r), {"expression": &"shout"})
	var held3: RigPose = p(both, {"hip": v(0.01, 0.53, 0.32), "hand_l": v(0.05, -0.05, 0.44), "hand_r": v(-0.04, -0.02, 0.47), "expression": &"fierce"})
	c[&"earth_masons_three:3"] = RigClip.move(&"earth_masons_three:3").key(0, hop).key(0.5, sit, FLOW).key(1, both, HIT) \
		.key(1.7, held3, FLOW).home(r, 0.62) \
		.event(0.5, &"cobble_pop", {"side": -1.0}).event(0.5, &"cobble_pop", {"side": 1.0}) \
		.event(0.5, &"dust", {"bone": &"foot_l", "size": 0.45}).event(0.5, &"dust", {"bone": &"foot_r", "size": 0.65}) \
		.event(1, &"cobble_trail", {"side": -1.0}).event(1, &"cobble_trail", {"side": 1.0})


## The two-palm push out of the long bow stance: Mitch's picture of this
## fighter, and the pose the last light and every send end in.
static func bow(r: RigPose) -> RigPose:
	return p(r, {
		"hip": v(0.01, 0.52, 0.28), "hip_rot": v(12, 16, 0), "trunk": v(8, -12, 0), "look": v(2, 0, 0),
		"foot_r": v(0.26, 0, 0.72), "step_r": v(0, -8, 0), "knee_r": v(0.4, 0, 1), "foot_l": v(-0.34, 0, -0.52), "step_l": v(8, 40, 0), "knee_l": v(-0.6, -0.2, 1),
		"hand_l": v(0.06, 0.0, 0.47), "aim_l": v(0.08, 1, 0.12), "face_l": v(0.02, 0, 1), "elbow_l": v(-1, -0.7, 0),
		"hand_r": v(-0.05, 0.03, 0.505), "aim_r": v(-0.08, 1, 0.12), "face_r": v(-0.02, 0, 1), "elbow_r": v(1, -0.7, 0),
		"grip_l": &"palm", "grip_r": &"palm",
	})


## Heavy, Heave the Lintel. Open the chest, drop, get both claws under the
## stone, strain against it while it does not move, and then it does.
static func _heavy(c: Dictionary[StringName, RigClip], r: RigPose) -> void:
	var horse: RigPose = p(r, {
		"hip": v(0, 0.60, 0), "hip_rot": v(4, 0, 0), "trunk": v(4, 0, 0), "look": v(6, 0, 0),
		"foot_l": v(-0.52, 0, 0.06), "step_l": v(0, 30, 0), "knee_l": v(-1, 0, 0.7), "foot_r": v(0.52, 0, 0.06), "step_r": v(0, -30, 0), "knee_r": v(1, 0, 0.7),
		"hand_l": v(0.04, -0.18, 0.26), "hand_r": v(-0.04, -0.18, 0.26), "aim_l": v(0.3, 0.2, 1), "aim_r": v(-0.3, 0.2, 1),
		"face_l": v(0, -1, 0), "face_r": v(0, -1, 0), "elbow_l": v(-1, -0.4, -0.2), "elbow_r": v(1, -0.4, -0.2),
		"grip_l": &"claw", "grip_r": &"claw",
	})
	var open: RigPose = p(horse, {
		"hip": v(0, 0.74, -0.06), "hip_rot": v(-6, 0, 0), "trunk": v(-16, 0, 0), "look": v(2, 0, 0),
		"foot_l": v(-0.46, 0.14, 0.12), "step_l": v(-14, 24, 0),
		"hand_l": v(-0.40, 0.16, 0.02), "hand_r": v(0.40, 0.16, 0.02), "aim_l": v(-1, 0.6, 0.2), "aim_r": v(1, 0.6, 0.2),
		"face_l": v(0.2, -0.2, 1), "face_r": v(-0.2, -0.2, 1), "elbow_l": v(-0.4, -1, -0.4), "elbow_r": v(0.4, -1, -0.4), "expression": &"grit",
	})
	var fall: RigPose = p(horse, {
		"hip": v(0, 0.50, -0.06), "hip_rot": v(16, 0, 0), "trunk": v(28, 0, 0), "look": v(18, 0, 0), "foot_l": v(-0.52, 0, 0.06), "foot_r": v(0.52, 0, 0.06),
		"hand_l": v(-0.20, -0.38, 0.26), "hand_r": v(0.20, -0.38, 0.26), "aim_l": v(0.2, -1, 0.4), "aim_r": v(-0.2, -1, 0.4), "face_l": v(0.8, 0, 0.6), "face_r": v(-0.8, 0, 0.6),
		"elbow_l": v(-1, 0, -0.2), "elbow_r": v(1, 0, -0.2), "expression": &"grit",
	})
	var scoop: RigPose = p(horse, {
		"hip": v(0, 0.40, -0.10), "hip_rot": v(20, 0, 0), "trunk": v(38, 0, 0), "look": v(14, 0, 0),
		"foot_l": v(-0.52, 0, 0.06), "foot_r": v(0.52, 0, 0.06),
		"hand_l": v(0.10, -0.46, 0.20), "hand_r": v(-0.10, -0.46, 0.20), "aim_l": v(0.2, -0.5, 1), "aim_r": v(-0.2, -0.5, 1),
		"face_l": v(0.2, 0.8, 0.5), "face_r": v(-0.2, 0.8, 0.5), "elbow_l": v(-1, 0.2, -0.2), "elbow_r": v(1, 0.2, -0.2), "expression": &"grit",
	})
	# The strain: the hips climb, the hands do not.
	var strain: RigPose = p(scoop, {"hip": v(0.01, 0.50, -0.12), "hip_rot": v(26, 0, 0), "trunk": v(34, 0, 0), "look": v(2, 0, 0),
		"hand_l": v(0.08, -0.49, 0.20), "hand_r": v(-0.08, -0.49, 0.20), "expression": &"shout"})
	var heave: RigPose = p(horse, {
		"hip": v(0, 0.80, 0.04), "hip_rot": v(-10, 0, 0), "trunk": v(-24, 0, 0), "look": v(-8, 0, 0),
		"foot_l": v(-0.52, 0, 0.06), "foot_r": v(0.52, 0, 0.06), "step_l": v(22, 26, 0), "step_r": v(22, -26, 0),
		"hand_l": v(-0.02, 0.34, 0.36), "hand_r": v(0.02, 0.34, 0.36), "aim_l": v(-0.1, 1, 0.4), "aim_r": v(0.1, 1, 0.4),
		"face_l": v(0, 0.5, 1), "face_r": v(0, 0.5, 1), "elbow_l": v(-1, -0.4, 0.2), "elbow_r": v(1, -0.4, 0.2),
		"expression": &"shout",
	})
	# Ends the way it began, sunk in the horse, the lintel's weight still in
	# both hands.
	var held: RigPose = p(horse, {
		"hip": v(0, 0.56, 0.02), "hip_rot": v(2, 0, 0), "trunk": v(-4, 0, 0), "look": v(-2, 0, 0), "foot_l": v(-0.52, 0, 0.06), "foot_r": v(0.52, 0, 0.06),
		"hand_l": v(-0.16, 0.24, 0.24), "hand_r": v(0.16, 0.24, 0.24), "aim_l": v(-0.3, 1, 0.1), "aim_r": v(0.3, 1, 0.1),
		"face_l": v(0.1, 0.4, 1), "face_r": v(-0.1, 0.4, 1), "elbow_l": v(-1, -0.6, 0), "elbow_r": v(1, -0.6, 0), "expression": &"grit",
	})
	c[&"earth_heave_the_lintel"] = RigClip.move(&"earth_heave_the_lintel").key(0, open).key(0.2, fall, FLOW).key(0.4, scoop, FLOW).key(0.6, strain, FLOW) \
		.key(0.8, p(strain, {"hip": v(-0.01, 0.56, -0.12), "trunk": v(32, 0, 0), "look": v(-4, 0, 0)}), FLOW) \
		.key(1, heave, HIT).key(1.8, p(heave, {"hip": v(0, 0.78, 0.02)}), FLOW) \
		.key(2.3, held, FLOW).home(r, 0.72) \
		.event(0.4, &"crack", {"ahead": 0.5, "size": 0.7}).event(0.6, &"dust", {"ahead": 0.5, "size": 0.8})


## Special, Stomp and Send. The first press: lean back, bring the knee as
## high as it goes, wait there, and drop the heel like a pile driver. The
## second: wind up until the back shows, set both palms on the standing rock,
## and go through it with the whole body.
static func _special(c: Dictionary[StringName, RigClip], r: RigPose) -> void:
	var gather: RigPose = p(r, {
		"hip": v(-0.08, 0.70, -0.04), "hip_rot": v(4, -20, 4), "trunk": v(10, 6, 0), "foot_l": v(-0.24, 0, 0.12), "step_l": v(0, 16, 0), "foot_r": v(0.26, 0.20, -0.02), "step_r": v(26, -24, 0), "knee_r": v(0.5, 0.2, 1),
		"hand_l": v(0.08, -0.36, 0.20), "hand_r": v(-0.08, -0.36, 0.20), "elbow_l": v(-1, 0, -0.2), "elbow_r": v(1, 0, -0.2), "aim_l": v(0.4, -1, 0.3), "aim_r": v(-0.4, -1, 0.3),
		"face_l": v(0, 0, -1), "face_r": v(0, 0, -1), "grip_l": &"fist", "expression": &"grit",
	})
	var knee: RigPose = p(r, {
		"hip": v(-0.10, 0.84, -0.06), "hip_rot": v(-16, -12, 8), "trunk": v(-18, 4, 4), "look": v(8, 0, 0),
		"foot_l": v(-0.22, 0, 0.06), "step_l": v(0, 20, 0), "knee_l": v(-0.5, 0, 1), "foot_r": v(0.18, 0.72, 0.30), "step_r": v(-26, -10, 0), "knee_r": v(0.4, 0.8, 1),
		"hand_l": v(-0.36, -0.22, 0.04), "hand_r": v(0.34, -0.24, -0.02), "aim_l": v(-0.6, -1, 0), "aim_r": v(0.6, -1, 0),
		"face_l": v(0, 0, -1), "face_r": v(0, 0, -1), "elbow_l": v(-0.6, 0.6, -0.6), "elbow_r": v(0.6, 0.6, -0.6), "grip_l": &"fist", "grip_r": &"fist", "expression": &"grit",
	})
	var stamp: RigPose = p(r, {
		"hip": v(0.04, 0.42, 0.06), "hip_rot": v(14, 6, 0), "trunk": v(28, 4, 0), "look": v(4, 0, 0),
		"foot_l": v(-0.46, 0, -0.10), "step_l": v(0, 40, 0), "knee_l": v(-1, 0, 0.6), "foot_r": v(0.42, 0, 0.32), "step_r": v(0, -18, 0), "knee_r": v(0.8, 0, 1),
		"hand_l": v(-0.30, -0.26, -0.16), "hand_r": v(0.30, -0.30, -0.12), "aim_l": v(-0.4, -1, -0.2), "aim_r": v(0.4, -1, -0.2),
		"face_l": v(0, 0, -1), "face_r": v(0, 0, -1), "elbow_l": v(-1, 0.6, -0.4), "elbow_r": v(1, 0.6, -0.4),
		"grip_l": &"fist", "grip_r": &"fist", "expression": &"shout",
	})
	var sunk: RigPose = p(stamp, {"hip": v(0.03, 0.46, 0.04)})
	# Up out of the squat with the rock, one hand under it.
	var follow: RigPose = p(stamp, {"hip": v(0.02, 0.60, 0.0), "hip_rot": v(4, -14, 0), "trunk": v(6, -8, 0), "look": v(-6, 0, 0), "expression": &"fierce",
		"hand_l": v(0.02, 0.10, 0.38), "aim_l": v(0, 1, 0.5), "face_l": v(0, 0.6, 1), "elbow_l": v(-0.8, -1, 0), "grip_l": &"claw",
		"hand_r": v(0.12, -0.28, -0.10), "elbow_r": v(0.8, 0.2, -1), "aim_r": v(0, 0.1, 1), "face_r": v(0, 1, 0)})
	c[&"earth_stomp_and_send"] = RigClip.move(&"earth_stomp_and_send") \
		.key(0, gather).key(0.33, knee, FLOW).key(0.66, p(knee, {"hip": v(-0.10, 0.86, -0.10), "trunk": v(-22, 4, 4), "foot_r": v(0.18, 0.80, 0.28)}), FLOW) \
		.key(1, stamp, HIT).key(2, sunk, FLOW).key(2.7, follow, FLOW).home(r, 0.35) \
		.event(1, &"crack", {"bone": &"foot_r", "size": 1.2})

	# Both hands draw back past the hip with the whole body wound behind
	# them, then the rear leg comes through.
	var coil: RigPose = p(r, {
		"hip": v(0.04, 0.50, -0.22), "hip_rot": v(8, -70, 0), "trunk": v(8, -34, 0), "look": v(4, 14, 0),
		"foot_l": v(-0.22, 0, 0.34), "step_l": v(0, -16, 0), "foot_r": v(0.32, 0, -0.44), "step_r": v(0, -86, 0), "knee_l": v(-0.3, 0, 1), "knee_r": v(1, 0, 0.1),
		"hand_r": v(0.14, -0.18, -0.20), "aim_r": v(0.3, 1, 0.2), "face_r": v(0.1, -0.2, 1), "elbow_r": v(1, 0.2, -0.8),
		"hand_l": v(0.24, -0.14, 0.16), "aim_l": v(0.4, 1, 0.1), "face_l": v(0.3, 0, 1), "elbow_l": v(-0.6, -1, 0), "expression": &"grit",
	})
	# The palms are on the rock and the rock has not moved yet.
	var press: RigPose = p(r, {
		"hip": v(0.0, 0.48, 0.08), "hip_rot": v(14, -6, 0), "trunk": v(16, 4, 0), "look": v(-4, 0, 0),
		"foot_l": v(-0.32, 0, -0.32), "step_l": v(12, 34, 0), "knee_l": v(-0.8, 0, 1), "foot_r": v(0.24, 0.03, 0.42), "step_r": v(-10, -6, 0), "knee_r": v(0.4, 0, 1),
		"hand_r": v(-0.02, -0.04, 0.28), "aim_r": v(0, 1, 0.05), "face_r": v(0, 0, 1), "elbow_r": v(1, -0.5, -0.4),
		"hand_l": v(0.02, -0.08, 0.26), "aim_l": v(0, 1, 0.05), "face_l": v(0, 0, 1), "elbow_l": v(-1, -0.5, -0.4), "expression": &"grit",
	})
	var drive: RigPose = p(bow(r), {"hip": v(0.01, 0.50, 0.32), "hip_rot": v(16, 14, 0), "trunk": v(14, -12, 0), "foot_r": v(0.26, 0, 0.76), "foot_l": v(-0.34, 0, -0.58), "step_l": v(18, 38, 0),
		"grip_l": &"spread", "grip_r": &"spread", "expression": &"shout"})
	var held: RigPose = p(drive, {"hip": v(0.01, 0.51, 0.36), "hand_l": v(0.06, -0.02, 0.44), "hand_r": v(-0.05, 0.01, 0.475)})
	c[&"earth_stomp_and_send:send"] = RigClip.move(&"earth_stomp_and_send:send").key(0, coil).key(0.5, press, FLOW).key(1, drive, HIT) \
		.key(1.7, held, FLOW).home(r, 0.66).event(1, &"palm_burst", {"bone": &"hand_r"})


## Signature, Quarry Day. Two stamps, the second deeper and wider, then both
## fists into the floor.
static func _signature(c: Dictionary[StringName, RigClip], r: RigPose) -> void:
	var up: RigPose = p(r, {
		"hip": v(-0.10, 0.80, -0.02), "hip_rot": v(-10, 0, 10), "trunk": v(-10, 0, 4), "look": v(8, 0, 0),
		"foot_l": v(-0.26, 0, 0.04), "step_l": v(0, 24, 0), "knee_l": v(-0.6, 0, 1), "foot_r": v(0.34, 0.50, 0.10), "step_r": v(-20, -24, 0), "knee_r": v(0.9, 0.5, 1),
		"hand_l": v(-0.30, -0.06, 0.12), "hand_r": v(0.30, -0.06, 0.12), "aim_l": v(-0.2, 1, 0.2), "aim_r": v(0.2, 1, 0.2),
		"face_l": v(1, 0, 0.2), "face_r": v(-1, 0, 0.2), "elbow_l": v(-1, -0.4, -0.2), "elbow_r": v(1, -0.4, -0.2), "grip_l": &"fist", "grip_r": &"fist", "expression": &"grit",
	})
	var down: RigPose = p(r, {
		"hip": v(0.02, 0.56, 0.0), "hip_rot": v(8, 0, 0), "trunk": v(14, 0, 0), "look": v(6, 0, 0),
		"foot_l": v(-0.42, 0, 0.02), "step_l": v(0, 30, 0), "knee_l": v(-1, 0, 0.7), "foot_r": v(0.46, 0, 0.10), "step_r": v(0, -30, 0), "knee_r": v(1, 0, 0.7),
		"hand_l": v(-0.22, -0.32, 0.06), "hand_r": v(0.22, -0.32, 0.06), "aim_l": v(-0.2, -1, 0.1), "aim_r": v(0.2, -1, 0.1),
		"face_l": v(0, 0, -1), "face_r": v(0, 0, -1), "elbow_l": v(-1, 0.4, -0.3), "elbow_r": v(1, 0.4, -0.3), "grip_l": &"fist", "grip_r": &"fist", "expression": &"shout",
	})
	var up_2: RigPose = p(up.mirrored(), {"foot_l": v(-0.36, 0.56, 0.12), "hip": v(0.10, 0.80, -0.06), "trunk": v(-14, 0, -5), "hand_l": v(-0.32, 0.02, 0.12), "hand_r": v(0.32, 0.02, 0.12)})
	var down_2: RigPose = p(down.mirrored(), {"hip": v(-0.02, 0.44, 0.0), "foot_l": v(-0.54, 0, 0.10), "foot_r": v(0.50, 0, 0.02), "trunk": v(20, 0, 0)})
	var raise: RigPose = p(down, {
		"hip": v(0, 0.76, -0.06), "hip_rot": v(-14, 0, 0), "trunk": v(-26, 0, 0), "look": v(-14, 0, 0), "foot_l": v(-0.52, 0, 0.02), "foot_r": v(0.54, 0, 0.06), "step_l": v(18, 26, 0), "step_r": v(18, -26, 0),
		"hand_l": v(-0.08, 0.48, -0.04), "hand_r": v(0.08, 0.48, -0.04), "aim_l": v(0.1, 1, -0.4), "aim_r": v(-0.1, 1, -0.4),
		"face_l": v(0, 0, 1), "face_r": v(0, 0, 1), "elbow_l": v(-1, 0.3, 0.4), "elbow_r": v(1, 0.3, 0.4),
		"expression": &"shout",
	})
	var slam: RigPose = p(down, {
		"hip": v(0, 0.36, 0.02), "hip_rot": v(26, 0, 0), "trunk": v(38, 0, 0), "look": v(4, 0, 0),
		"foot_l": v(-0.58, 0, 0.0), "foot_r": v(0.58, 0, 0.0),
		"hand_l": v(0.06, -0.47, 0.16), "hand_r": v(-0.06, -0.47, 0.16), "aim_l": v(0, -1, 0.1), "aim_r": v(0, -1, 0.1),
		"face_l": v(0, 0, -1), "face_r": v(0, 0, -1), "elbow_l": v(-1, 0.3, -0.1), "elbow_r": v(1, 0.3, -0.1),
		"expression": &"shout",
	})
	# One effort for each ring. The fists drive the first one out. For the
	# second the palms come up a hand's breadth and press down again, and the
	# last and tallest is scooped off the floor and heaved up on both arms.
	var coil: RigPose = p(slam, {
		"hip": v(0, 0.46, -0.05), "hip_rot": v(14, 0, 0), "trunk": v(22, 0, 0), "look": v(4, 0, 0),
		"hand_l": v(-0.08, -0.18, 0.24), "hand_r": v(0.08, -0.18, 0.24), "aim_l": v(0.3, 0.6, 0.8), "aim_r": v(-0.3, 0.6, 0.8),
		"face_l": v(0, -0.9, 0.6), "face_r": v(0, -0.9, 0.6), "elbow_l": v(-1, 0, -0.5), "elbow_r": v(1, 0, -0.5),
		"grip_l": &"palm", "grip_r": &"palm", "expression": &"grit",
	})
	var press: RigPose = p(slam, {
		"hip": v(0, 0.37, 0.03), "hip_rot": v(20, 0, 0), "trunk": v(29, 0, 0), "look": v(-4, 0, 0),
		"hand_l": v(-0.24, -0.42, 0.24), "hand_r": v(0.24, -0.42, 0.24), "aim_l": v(-0.3, 0, 1), "aim_r": v(0.3, 0, 1),
		"face_l": v(0, -1, 0.1), "face_r": v(0, -1, 0.1), "elbow_l": v(-1, 0.4, -0.2), "elbow_r": v(1, 0.4, -0.2),
		"grip_l": &"palm", "grip_r": &"palm", "expression": &"grit",
	})
	var scoop: RigPose = p(press, {
		"hip": v(0, 0.35, 0.05), "hip_rot": v(24, 0, 0), "trunk": v(37, 0, 0), "look": v(-6, 0, 0),
		"hand_l": v(-0.10, -0.46, 0.27), "hand_r": v(0.10, -0.46, 0.27), "aim_l": v(0.4, 0, 1), "aim_r": v(-0.4, 0, 1),
		"face_l": v(0, 1, 0.2), "face_r": v(0, 1, 0.2),
	})
	var heave: RigPose = p(press, {
		"hip": v(0, 0.60, -0.06), "hip_rot": v(-6, 0, 0), "trunk": v(-12, 0, 0), "look": v(-2, 0, 0),
		"hand_l": v(-0.38, 0.20, 0.20), "hand_r": v(0.38, 0.20, 0.20), "aim_l": v(-0.7, 0.2, 0.7), "aim_r": v(0.7, 0.2, 0.7),
		"face_l": v(0, 1, 0), "face_r": v(0, 1, 0), "elbow_l": v(-0.5, -1, 0), "elbow_r": v(0.5, -1, 0),
		"expression": &"shout",
	})
	var let_down: RigPose = p(press, {
		"hip": v(0, 0.50, 0), "hip_rot": v(4, 0, 0), "trunk": v(10, 0, 0), "look": v(2, 0, 0),
		"hand_l": v(-0.06, -0.24, 0.30), "hand_r": v(0.06, -0.24, 0.30), "aim_l": v(0.8, -0.3, 0.7), "aim_r": v(-0.8, -0.3, 0.7),
		"elbow_l": v(-1, 0, -0.3), "elbow_r": v(1, 0, -0.3), "expression": &"fierce",
	})
	c[&"earth_quarry_day"] = RigClip.move(&"earth_quarry_day").key(0, up).key(0.32, down, HIT).key(0.48, up_2, FLOW).key(0.64, down_2, HIT) \
		.key(0.84, raise, FLOW).key(1, slam, HIT).key(1.12, p(slam, {"hip": v(0, 0.38, 0.02)}), FLOW) \
		.key(1.24, coil, FLOW).key(1.34, press, HIT).key(1.50, scoop, FLOW) \
		.key(1.72, heave, HIT).key(2.05, p(heave, {"hip": v(0, 0.55, -0.03), "trunk": v(-7, 0, 0), "hand_l": v(-0.40, 0.13, 0.20), "hand_r": v(0.40, 0.13, 0.20), "expression": &"grit"}), FLOW) \
		.key(2.5, let_down, FLOW).home(r, 0.6) \
		.event(0.32, &"crack", {"bone": &"foot_r", "size": 1.0}).event(0.64, &"crack", {"bone": &"foot_l", "size": 1.5}) \
		.event(1, &"crack", {"ahead": 0.35, "size": 2.4})
