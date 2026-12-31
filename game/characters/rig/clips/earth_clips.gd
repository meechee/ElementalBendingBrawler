class_name EarthClips
extends ClipSet
## The Stonewright. Body mechanics from Hung Gar: low, rooted stances, the
## horse stance above all, bridge hands and tiger claws, power sent down into
## the ground before it goes out. Chu Gar shapes the close work: elbows
## tucked, short strikes. The choreography is this game's own.


static func ready() -> RigPose:
	# The horse stance, low and wide, turned a little side-on: a bridge
	# forearm in front, the other fist packed at the hip.
	return p(null, {
		"hip": v(0, 0.60, 0.0), "hip_rot": v(6, -34, 0), "trunk": v(8, 16, 0), "look": v(4, 0, 0),
		"foot_l": v(-0.35, 0, 0.32), "step_l": v(0, 8, 0), "knee_l": v(-0.6, 0, 1),
		"foot_r": v(0.38, 0, -0.30), "step_r": v(0, -60, 0), "knee_r": v(1, 0, 0.3),
		"hand_l": v(0.02, -0.02, 0.42), "elbow_l": v(-0.6, -1, -0.1), "aim_l": v(0.05, 1, 0.5), "face_l": v(0.35, -0.1, 1),
		"hand_r": v(0.07, -0.33, -0.03), "elbow_r": v(0.6, 0.1, -1), "aim_r": v(-0.15, 0.05, 1), "face_r": v(0, 1, 0),
		"grip_l": &"claw", "grip_r": &"fist", "expression": &"fierce",
	})


static func build() -> Dictionary[StringName, RigClip]:
	var r: RigPose = ready()
	var c: Dictionary[StringName, RigClip] = reactions(r)
	# He breathes; he does not bounce.
	c[&"idle"] = RigClip.timed(&"idle", 80.0, true).key(0, r).key(40, p(r, {
		"hip": v(0, 0.580, 0.0), "trunk": v(11, 16, 0), "hand_l": v(0.02, -0.05, 0.41), "hand_r": v(0.07, -0.345, -0.04)}))
	c[&"run"] = _tread(r)

	# Guard, Terrace: a stamp, then both forearms up like a wall, elbows in.
	var lift: RigPose = p(r, {"hip": v(0.04, 0.76, -0.04), "hip_rot": v(0, -8, 0), "trunk": v(-6, 0, 0), "foot_l": v(-0.30, 0.24, 0.26), "step_l": v(-16, 10, 0),
		"hand_l": v(-0.06, -0.24, 0.20), "hand_r": v(0.06, -0.24, 0.20), "elbow_l": v(-1, 0, -0.4), "elbow_r": v(1, 0, -0.4), "grip_l": &"fist", "expression": &"grit"})
	var wall: RigPose = p(r, {
		"hip": v(0, 0.55, 0.02), "hip_rot": v(4, 0, 0), "trunk": v(12, 0, 0), "look": v(10, 0, 0),
		"foot_l": v(-0.44, 0, 0.12), "step_l": v(0, 30, 0), "knee_l": v(-1, 0, 0.7), "foot_r": v(0.44, 0, -0.04), "step_r": v(0, -30, 0), "knee_r": v(1, 0, 0.7),
		"hand_l": v(0.12, 0.02, 0.30), "aim_l": v(0, 1, 0.1), "face_l": v(0.2, 0, -1), "elbow_l": v(-0.2, -1, 0.1),
		"hand_r": v(-0.12, 0.02, 0.30), "aim_r": v(0, 1, 0.1), "face_r": v(-0.2, 0, -1), "elbow_r": v(0.2, -1, 0.1),
		"grip_l": &"fist", "grip_r": &"fist", "expression": &"grit",
	})
	c[&"guard"] = RigClip.timed(&"guard", 15.0).key(0, lift).key(5, p(wall, {"squash": 0.92}), HOLD).key(10, wall, HOLD).event(5, &"dust", {"bone": &"foot_l", "size": 0.7})

	# Mobility, Ground Swell: drop low and ride it, lead foot sliding.
	var crouch: RigPose = p(r, {"hip": v(0, 0.46, -0.10), "trunk": v(30, 10, 0), "hand_l": v(-0.04, -0.34, 0.24), "hand_r": v(0.10, -0.30, -0.20), "squash": 0.90, "expression": &"grit"})
	var slide: RigPose = p(r, {
		"hip": v(0, 0.40, 0.0), "hip_rot": v(6, -52, 0), "trunk": v(20, 14, 0), "look": v(4, 0, 0),
		"foot_l": v(-0.14, 0, 0.74), "step_l": v(-10, -10, 0), "knee_l": v(-0.3, 1, 0.8), "foot_r": v(0.30, 0, -0.30), "step_r": v(42, -70, 0), "knee_r": v(1, 0.3, 0.4),
		"hand_l": v(-0.06, -0.24, 0.42), "aim_l": v(0, -0.2, 1), "face_l": v(0, -1, 0), "elbow_l": v(-1, 0.0, -0.2),
		"hand_r": v(0.24, 0.02, -0.38), "aim_r": v(0.5, 0.1, -1), "face_r": v(0, -1, 0), "elbow_r": v(0.6, -0.8, -0.4),
		"grip_l": &"palm", "grip_r": &"palm",
	})
	c[&"dash"] = RigClip.timed(&"dash", 22.0).key(0, crouch).key(5, slide, HOLD).key(16, p(slide, {"hip": v(0, 0.44, 0.02), "hand_r": v(0.26, 0.08, -0.36)}), LINEAR).key(22, r, SLOW) \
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
		"hip": v(-0.02, 0.66, 0), "hip_rot": v(12, 16, 0), "trunk": v(14, -34, 0), "look": v(2, 0, 0),
		"foot_r": v(0.22, 0.03, 0.52), "step_r": v(-20, -10, 0), "knee_r": v(0.5, 0, 1),
		"foot_l": v(-0.22, 0.05, -0.52), "step_l": v(48, 14, 0), "knee_l": v(-0.5, 0, 1),
		"hand_l": v(-0.02, -0.16, 0.36), "elbow_l": v(-1, -0.5, -0.1), "aim_l": v(0.3, 0.5, 1), "face_l": v(1, 0, 0),
		"hand_r": v(0.16, -0.26, -0.28), "elbow_r": v(1, 0.3, -0.6), "aim_r": v(0, -0.6, 1), "face_r": v(-1, 0, 0),
		"grip_l": &"fist", "grip_r": &"fist", "expression": &"grit",
	})
	var down: RigPose = p(contact, {
		"hip": v(0.03, 0.63, 0), "hip_rot": v(14, 8, 0), "trunk": v(16, -16, 0),
		"foot_r": v(0.24, 0, 0.22), "step_r": v(0, -12, 0), "foot_l": v(-0.24, 0.26, -0.40), "step_l": v(70, 14, 0),
		"hand_l": v(-0.06, -0.24, 0.26), "hand_r": v(0.14, -0.30, -0.12), "squash": 0.97,
	})
	var passing: RigPose = p(contact, {
		"hip": v(0.05, 0.65, 0), "hip_rot": v(13, -4, 0), "trunk": v(15, 8, 0),
		"foot_r": v(0.24, 0, -0.12), "step_r": v(6, -12, 0), "foot_l": v(-0.26, 0.24, 0.10), "step_l": v(18, 14, 0),
		"hand_l": v(-0.12, -0.32, 0.06), "hand_r": v(0.10, -0.30, 0.10), "elbow_l": v(-1, 0, -0.6), "elbow_r": v(1, 0, -0.4),
	})
	var reach: RigPose = p(contact, {
		"hip": v(0.03, 0.67, 0), "hip_rot": v(12, -14, 0), "trunk": v(14, 28, 0),
		"foot_r": v(0.23, 0.02, -0.42), "step_r": v(34, -12, 0), "foot_l": v(-0.24, 0.16, 0.44), "step_l": v(-14, 12, 0),
		"hand_l": v(-0.16, -0.28, -0.22), "elbow_l": v(-1, 0.3, -0.6), "hand_r": v(0.02, -0.18, 0.32), "elbow_r": v(1, -0.5, -0.1),
	})
	var c: RigClip = RigClip.timed(&"run", 40.0, true)
	var seq: Array[RigPose] = [contact, down, passing, reach]
	for i: int in 4:
		c.key(i * 5.0, seq[i], LINEAR)
		c.key(20.0 + i * 5.0, seq[i].mirrored(), LINEAR)
	return c.event(5.0, &"step", {"bone": &"foot_r"}).event(25.0, &"step", {"bone": &"foot_l"})


## Light, Mason's Three. A heel stamped beside the body pops a cobble out of
## the floor; a short bridge hand on the same side drives it. Lead side
## first, then the rear with the hips thrown square behind it, then both out
## of the deepest stance. Each has one drawing to lift, one to sink and coil,
## and then lands: nothing in between.
static func _light(c: Dictionary[StringName, RigClip], r: RigPose) -> void:
	var tap_up: RigPose = p(r, {"hip": v(0.05, 0.70, -0.06), "hip_rot": v(-2, -30, 0), "trunk": v(-4, 24, 0),
		"foot_l": v(-0.32, 0.20, 0.32), "step_l": v(-24, 4, 0), "hand_r": v(0.02, -0.18, 0.26), "aim_r": v(0, 0.6, 1), "face_r": v(-1, 0, 0), "elbow_r": v(0.8, -1, 0),
		"hand_l": v(-0.02, -0.12, 0.16), "elbow_l": v(-1, 0, -0.6), "aim_l": v(0.2, 0.6, 1), "face_l": v(1, 0, 0), "grip_l": &"fist", "expression": &"grit"})
	var tap_down: RigPose = p(tap_up, {"hip": v(0.03, 0.52, -0.08), "hip_rot": v(8, -36, 0), "trunk": v(12, 44, 0),
		"foot_l": v(-0.36, 0, 0.36), "step_l": v(0, 4, 0), "hand_l": v(-0.02, -0.24, -0.10), "elbow_l": v(-0.8, 0.2, -1), "aim_l": v(0, 0.1, 1), "face_l": v(0, 1, 0),
		"hand_r": v(-0.04, -0.10, 0.36), "squash": 0.92})
	var drive_lead: RigPose = p(r, {
		"hip": v(-0.02, 0.54, 0.20), "hip_rot": v(8, -62, 0), "trunk": v(6, -20, 8), "look": v(2, 4, 0),
		"foot_l": v(-0.24, 0, 0.66), "step_l": v(0, 0, 0), "knee_l": v(-0.4, 0, 1), "foot_r": v(0.30, 0, -0.42), "step_r": v(0, -70, 0), "knee_r": v(1, 0, 0.5),
		"hand_l": v(0.02, -0.02, 0.52), "aim_l": v(0, 0.02, 1), "face_l": v(1, 0, 0), "elbow_l": v(-0.8, -0.8, 0), "grip_l": &"fist",
		"hand_r": v(0.10, -0.22, -0.22), "elbow_r": v(0.8, 0.4, -1), "aim_r": v(-0.1, 0.2, 1), "face_r": v(0, 1, 0),
		"expression": &"shout", "stretch_l": 1.30, "size_l": 1.35,
	})
	var held: RigPose = p(drive_lead, {"stretch_l": 1.06, "size_l": 1.15, "hip": v(-0.02, 0.55, 0.22), "expression": &"fierce"})
	c[&"earth_masons_three"] = RigClip.move(&"earth_masons_three").key(0, tap_up).key(0.5, tap_down, HOLD).key(1, drive_lead, HOLD) \
		.key(1.6, held, HOLD).key(2.5, p(held, {"stretch_l": 1.0, "size_l": 1.0, "hip": v(-0.02, 0.57, 0.16), "hand_l": v(0.02, -0.06, 0.46)}), SLOW) \
		.event(0.5, &"cobble_pop", {"side": -1.0}).event(0.5, &"dust", {"bone": &"foot_l", "size": 0.8}).event(1, &"cobble_trail", {"side": -1.0})

	var tap2_up: RigPose = p(r, {"hip": v(-0.06, 0.68, 0.06), "hip_rot": v(2, -20, 0), "trunk": v(4, -8, 0),
		"foot_r": v(0.38, 0.20, -0.22), "step_r": v(-20, -46, 0), "hand_r": v(0.10, -0.14, 0.06), "elbow_r": v(1, 0, -0.6), "aim_r": v(-0.2, 0.7, 1), "face_r": v(-1, 0, 0),
		"hand_l": v(0.08, -0.06, 0.40), "grip_l": &"fist", "expression": &"grit"})
	var tap2_down: RigPose = p(tap2_up, {"hip": v(0.02, 0.51, -0.06), "hip_rot": v(8, -52, 0), "trunk": v(10, -34, 0),
		"foot_r": v(0.42, 0, -0.30), "step_r": v(0, -56, 0), "hand_r": v(0.08, -0.24, -0.22), "elbow_r": v(0.7, 0.3, -1), "aim_r": v(0, 0.1, 1), "face_r": v(0, 1, 0),
		"hand_l": v(0.10, 0.0, 0.42), "aim_l": v(0.4, 0.8, 0.5), "squash": 0.92})
	var drive_rear: RigPose = p(r, {
		"hip": v(0.0, 0.57, 0.28), "hip_rot": v(12, 24, 0), "trunk": v(14, 30, -4), "look": v(0, 0, 0),
		"foot_l": v(-0.28, 0, 0.62), "step_l": v(0, 6, 0), "knee_l": v(-0.4, 0, 1), "foot_r": v(0.30, 0, -0.56), "step_r": v(26, -34, 0), "knee_r": v(0.4, -0.3, 1),
		"hand_r": v(-0.10, -0.02, 0.52), "aim_r": v(0, 0.02, 1), "face_r": v(-1, 0, 0), "elbow_r": v(0.8, -0.7, 0),
		"hand_l": v(-0.06, -0.22, -0.18), "aim_l": v(0.1, 0.2, 1), "face_l": v(0, 1, 0), "elbow_l": v(-0.8, 0.4, -1), "grip_l": &"fist",
		"expression": &"shout", "stretch_r": 1.30, "size_r": 1.35,
	})
	var held2: RigPose = p(drive_rear, {"stretch_r": 1.06, "size_r": 1.15, "hip": v(0, 0.58, 0.30), "expression": &"fierce"})
	c[&"earth_masons_three:2"] = RigClip.move(&"earth_masons_three:2").key(0, tap2_up).key(0.5, tap2_down, HOLD).key(1, drive_rear, HOLD) \
		.key(1.6, held2, HOLD).key(2.5, p(held2, {"stretch_r": 1.0, "size_r": 1.0, "hip": v(0, 0.59, 0.22), "hand_r": v(-0.08, -0.06, 0.46)}), SLOW) \
		.event(0.5, &"cobble_pop", {"side": 1.0}).event(0.5, &"dust", {"bone": &"foot_r", "size": 0.8}).event(1, &"cobble_trail", {"side": 1.0})

	# Square on: a hop off both feet, down on both heels, both arms.
	var hop: RigPose = p(r, {"hip": v(0, 0.92, 0), "hip_rot": v(-6, 0, 0), "trunk": v(-10, 0, 0), "look": v(6, 0, 0),
		"foot_l": v(-0.30, 0.26, -0.02), "step_l": v(24, 18, 0), "foot_r": v(0.30, 0.22, -0.06), "step_r": v(24, -18, 0), "knee_l": v(-0.8, 0, 1), "knee_r": v(0.8, 0, 1),
		"hand_l": v(-0.22, 0.10, 0.04), "hand_r": v(0.22, 0.10, 0.04), "grip_l": &"fist", "aim_l": v(0, 1, 0.2), "aim_r": v(0, 1, 0.2), "face_l": v(0.2, 0, 1), "face_r": v(-0.2, 0, 1),
		"elbow_l": v(-1, -0.5, -0.4), "elbow_r": v(1, -0.5, -0.4), "expression": &"grit", "squash": 1.05})
	var sit: RigPose = p(hop, {"hip": v(0, 0.44, -0.08), "hip_rot": v(10, 0, 0), "trunk": v(16, 0, 0), "look": v(10, 0, 0),
		"foot_l": v(-0.50, 0, 0.10), "step_l": v(0, 30, 0), "knee_l": v(-1, 0, 0.8), "foot_r": v(0.50, 0, 0.02), "step_r": v(0, -30, 0), "knee_r": v(1, 0, 0.8),
		"hand_l": v(-0.04, -0.26, -0.18), "hand_r": v(0.04, -0.26, -0.18), "aim_l": v(0, 0.1, 1), "aim_r": v(0, 0.1, 1), "face_l": v(0, 1, 0), "face_r": v(0, 1, 0),
		"elbow_l": v(-1, 0.3, -1), "elbow_r": v(1, 0.3, -1), "squash": 0.88})
	var both: RigPose = p(sit, {
		"hip": v(0, 0.50, 0.16), "hip_rot": v(8, 0, 0), "trunk": v(18, 0, 0), "look": v(2, 0, 0),
		"hand_l": v(0.06, -0.02, 0.52), "hand_r": v(-0.06, -0.02, 0.52), "aim_l": v(0, 0.02, 1), "aim_r": v(0, 0.02, 1),
		"face_l": v(1, 0, 0), "face_r": v(-1, 0, 0), "elbow_l": v(-1, -0.4, 0), "elbow_r": v(1, -0.4, 0),
		"expression": &"shout", "stretch_l": 1.26, "stretch_r": 1.26, "size_l": 1.32, "size_r": 1.32, "squash": 1.0,
	})
	var held3: RigPose = p(both, {"stretch_l": 1.05, "stretch_r": 1.05, "size_l": 1.14, "size_r": 1.14, "expression": &"fierce"})
	c[&"earth_masons_three:3"] = RigClip.move(&"earth_masons_three:3").key(0, hop).key(0.5, sit, HOLD).key(1, both, HOLD) \
		.key(1.6, held3, HOLD).key(2.5, p(held3, {"stretch_l": 1.0, "stretch_r": 1.0, "size_l": 1.0, "size_r": 1.0, "hip": v(0, 0.52, 0.10), "hand_l": v(0.04, -0.08, 0.44), "hand_r": v(-0.04, -0.08, 0.44)}), SLOW) \
		.event(0.5, &"cobble_pop", {"side": -1.0}).event(0.5, &"cobble_pop", {"side": 1.0}) \
		.event(0.5, &"dust", {"bone": &"foot_l", "size": 0.7}).event(0.5, &"dust", {"bone": &"foot_r", "size": 0.7}) \
		.event(1, &"cobble_trail", {"side": -1.0}).event(1, &"cobble_trail", {"side": 1.0})


## Heavy, Heave the Lintel. Open the chest, drop, get both claws under the
## stone, strain against it while it does not move, and then it does.
static func _heavy(c: Dictionary[StringName, RigClip], r: RigPose) -> void:
	var horse: RigPose = p(r, {
		"hip": v(0, 0.60, 0), "hip_rot": v(4, 0, 0), "trunk": v(4, 0, 0), "look": v(6, 0, 0),
		"foot_l": v(-0.48, 0, 0.06), "step_l": v(0, 30, 0), "knee_l": v(-1, 0, 0.7), "foot_r": v(0.48, 0, 0.06), "step_r": v(0, -30, 0), "knee_r": v(1, 0, 0.7),
		"hand_l": v(0.04, -0.18, 0.26), "hand_r": v(-0.04, -0.18, 0.26), "aim_l": v(0.3, 0.2, 1), "aim_r": v(-0.3, 0.2, 1),
		"face_l": v(0, -1, 0), "face_r": v(0, -1, 0), "elbow_l": v(-1, -0.4, -0.2), "elbow_r": v(1, -0.4, -0.2),
		"grip_l": &"claw", "grip_r": &"claw",
	})
	var open: RigPose = p(horse, {
		"hip": v(0, 0.74, -0.06), "hip_rot": v(-6, 0, 0), "trunk": v(-16, 0, 0), "look": v(2, 0, 0),
		"foot_l": v(-0.44, 0.10, 0.10), "step_l": v(-14, 24, 0),
		"hand_l": v(-0.40, 0.16, 0.02), "hand_r": v(0.40, 0.16, 0.02), "aim_l": v(-1, 0.6, 0.2), "aim_r": v(1, 0.6, 0.2),
		"face_l": v(0.2, -0.2, 1), "face_r": v(-0.2, -0.2, 1), "elbow_l": v(-0.4, -1, -0.4), "elbow_r": v(0.4, -1, -0.4), "expression": &"grit", "squash": 1.03,
	})
	var fall: RigPose = p(horse, {
		"hip": v(0, 0.50, -0.06), "hip_rot": v(16, 0, 0), "trunk": v(28, 0, 0), "look": v(18, 0, 0), "foot_l": v(-0.52, 0, 0.06), "foot_r": v(0.52, 0, 0.06),
		"hand_l": v(-0.20, -0.38, 0.26), "hand_r": v(0.20, -0.38, 0.26), "aim_l": v(0.2, -1, 0.4), "aim_r": v(-0.2, -1, 0.4), "face_l": v(0.8, 0, 0.6), "face_r": v(-0.8, 0, 0.6),
		"elbow_l": v(-1, 0, -0.2), "elbow_r": v(1, 0, -0.2), "expression": &"grit", "stretch_l": 1.12, "stretch_r": 1.12,
	})
	var scoop: RigPose = p(horse, {
		"hip": v(0, 0.40, -0.10), "hip_rot": v(20, 0, 0), "trunk": v(38, 0, 0), "look": v(14, 0, 0),
		"foot_l": v(-0.54, 0, 0.06), "foot_r": v(0.54, 0, 0.06),
		"hand_l": v(0.10, -0.46, 0.20), "hand_r": v(-0.10, -0.46, 0.20), "aim_l": v(0.2, -0.5, 1), "aim_r": v(-0.2, -0.5, 1),
		"face_l": v(0.2, 0.8, 0.5), "face_r": v(-0.2, 0.8, 0.5), "elbow_l": v(-1, 0.2, -0.2), "elbow_r": v(1, 0.2, -0.2), "squash": 0.90, "expression": &"grit",
	})
	# The strain: the hips climb, the hands do not.
	var strain: RigPose = p(scoop, {"hip": v(0.01, 0.50, -0.12), "hip_rot": v(26, 0, 0), "trunk": v(34, 0, 0), "look": v(2, 0, 0), "squash": 1.0,
		"hand_l": v(0.08, -0.49, 0.20), "hand_r": v(-0.08, -0.49, 0.20), "expression": &"shout"})
	var heave: RigPose = p(horse, {
		"hip": v(0, 0.80, 0.04), "hip_rot": v(-10, 0, 0), "trunk": v(-24, 0, 0), "look": v(-8, 0, 0),
		"foot_l": v(-0.46, 0, 0.04), "foot_r": v(0.46, 0, 0.04), "step_l": v(22, 26, 0), "step_r": v(22, -26, 0),
		"hand_l": v(-0.02, 0.34, 0.36), "hand_r": v(0.02, 0.34, 0.36), "aim_l": v(-0.1, 1, 0.4), "aim_r": v(0.1, 1, 0.4),
		"face_l": v(0, 0.5, 1), "face_r": v(0, 0.5, 1), "elbow_l": v(-1, -0.4, 0.2), "elbow_r": v(1, -0.4, 0.2),
		"expression": &"shout", "stretch_l": 1.28, "stretch_r": 1.28, "size_l": 1.25, "size_r": 1.25, "squash": 1.08,
	})
	# Ends the way it began, sunk in the horse, the lintel's weight still in
	# both hands.
	var held: RigPose = p(horse, {
		"hip": v(0, 0.56, 0.02), "hip_rot": v(2, 0, 0), "trunk": v(-4, 0, 0), "look": v(-2, 0, 0), "foot_l": v(-0.50, 0, 0.06), "foot_r": v(0.50, 0, 0.06),
		"hand_l": v(-0.16, 0.24, 0.24), "hand_r": v(0.16, 0.24, 0.24), "aim_l": v(-0.3, 1, 0.1), "aim_r": v(0.3, 1, 0.1),
		"face_l": v(0.1, 0.4, 1), "face_r": v(-0.1, 0.4, 1), "elbow_l": v(-1, -0.6, 0), "elbow_r": v(1, -0.6, 0), "expression": &"grit",
	})
	c[&"earth_heave_the_lintel"] = RigClip.move(&"earth_heave_the_lintel").key(0, open).key(0.2, fall, HOLD).key(0.4, scoop, HOLD).key(0.6, strain, HOLD) \
		.key(0.8, p(strain, {"hip": v(-0.01, 0.56, -0.12), "trunk": v(32, 0, 0), "look": v(-4, 0, 0)}), HOLD) \
		.key(1, heave, HOLD).key(1.8, p(heave, {"stretch_l": 1.08, "stretch_r": 1.08, "size_l": 1.1, "size_r": 1.1, "squash": 1.02, "hip": v(0, 0.78, 0.02)}), HOLD) \
		.key(2.2, p(held, {"squash": 0.92}), HOLD).key(2.45, held, HOLD).key(3, p(held, {"hand_l": v(-0.06, -0.02, 0.34), "hand_r": v(0.06, -0.02, 0.34), "expression": &"fierce"}), SLOW) \
		.event(0.4, &"crack", {"ahead": 0.5, "size": 0.7}).event(0.6, &"dust", {"ahead": 0.5, "size": 0.8})


## Special, Stomp and Send. The first press: lean back, bring the knee as
## high as it goes, wait there, and drop the heel like a pile driver. The
## second: wind up until the back shows, set the palm on the standing rock,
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
		"face_l": v(0, 0, -1), "face_r": v(0, 0, -1), "elbow_l": v(-0.6, 0.6, -0.6), "elbow_r": v(0.6, 0.6, -0.6), "grip_l": &"fist", "grip_r": &"fist", "expression": &"grit", "squash": 1.04,
	})
	var stamp: RigPose = p(r, {
		"hip": v(0.04, 0.42, 0.06), "hip_rot": v(14, 6, 0), "trunk": v(28, 4, 0), "look": v(4, 0, 0),
		"foot_l": v(-0.46, 0, -0.10), "step_l": v(0, 40, 0), "knee_l": v(-1, 0, 0.6), "foot_r": v(0.42, 0, 0.32), "step_r": v(0, -18, 0), "knee_r": v(0.8, 0, 1),
		"hand_l": v(-0.30, -0.26, -0.16), "hand_r": v(0.30, -0.30, -0.12), "aim_l": v(-0.4, -1, -0.2), "aim_r": v(0.4, -1, -0.2),
		"face_l": v(0, 0, -1), "face_r": v(0, 0, -1), "elbow_l": v(-1, 0.6, -0.4), "elbow_r": v(1, 0.6, -0.4),
		"grip_l": &"fist", "grip_r": &"fist", "expression": &"shout", "squash": 0.86, "stretch_leg_r": 1.0,
	})
	var sunk: RigPose = p(stamp, {"squash": 1.0, "hip": v(0.03, 0.46, 0.04)})
	# Up out of the squat with the rock, one hand under it.
	var follow: RigPose = p(stamp, {"squash": 1.03, "hip": v(0.02, 0.60, 0.0), "hip_rot": v(4, -14, 0), "trunk": v(6, -8, 0), "look": v(-6, 0, 0), "expression": &"fierce",
		"hand_l": v(0.02, 0.10, 0.38), "aim_l": v(0, 1, 0.5), "face_l": v(0, 0.6, 1), "elbow_l": v(-0.8, -1, 0), "grip_l": &"claw",
		"hand_r": v(0.12, -0.28, -0.10), "elbow_r": v(0.8, 0.2, -1), "aim_r": v(0, 0.1, 1), "face_r": v(0, 1, 0)})
	c[&"earth_stomp_and_send"] = RigClip.move(&"earth_stomp_and_send") \
		.key(0, gather).key(0.33, knee, HOLD).key(0.66, p(knee, {"hip": v(-0.10, 0.86, -0.10), "trunk": v(-22, 4, 4), "foot_r": v(0.18, 0.80, 0.28), "squash": 1.07}), HOLD) \
		.key(1, stamp, HOLD).key(2, p(stamp, {"squash": 0.93}), HOLD).key(2.2, sunk, HOLD).key(2.8, follow, HOLD) \
		.event(1, &"crack", {"bone": &"foot_r", "size": 1.2})

	var coil: RigPose = p(r, {
		"hip": v(0.02, 0.56, -0.20), "hip_rot": v(8, -74, 0), "trunk": v(10, -40, 0), "look": v(6, 20, 0),
		"foot_l": v(-0.20, 0, 0.36), "step_l": v(0, -20, 0), "foot_r": v(0.30, 0, -0.42), "step_r": v(0, -86, 0), "knee_l": v(-0.3, 0, 1), "knee_r": v(1, 0, 0.1),
		"hand_r": v(0.16, -0.16, -0.34), "aim_r": v(0.5, 1, -0.2), "face_r": v(0, 0, 1), "elbow_r": v(1, 0.2, -0.8), "grip_r": &"palm",
		"hand_l": v(0.22, 0.02, 0.36), "aim_l": v(0.5, 1, 0.2), "face_l": v(0.6, 0, 1), "elbow_l": v(-0.6, -1, 0), "grip_l": &"palm", "expression": &"grit", "squash": 0.96,
	})
	# The palm is on the rock and the rock has not moved yet.
	var press: RigPose = p(r, {
		"hip": v(0.0, 0.50, 0.10), "hip_rot": v(14, -10, 0), "trunk": v(20, 0, 0), "look": v(-4, 0, 0),
		"foot_l": v(-0.30, 0, -0.30), "step_l": v(16, 30, 0), "knee_l": v(-0.8, 0, 1), "foot_r": v(0.22, 0.03, 0.40), "step_r": v(-10, -6, 0), "knee_r": v(0.4, 0, 1),
		"hand_r": v(0.0, -0.04, 0.30), "aim_r": v(0.1, 1, 0.05), "face_r": v(0, 0, 1), "elbow_r": v(1, -0.5, -0.4), "grip_r": &"palm", "size_r": 1.15,
		"hand_l": v(-0.10, -0.18, 0.02), "aim_l": v(0, 0.4, 1), "face_l": v(1, 0, 0), "elbow_l": v(-1, 0, -0.8), "grip_l": &"fist", "expression": &"grit", "squash": 0.95,
	})
	var drive: RigPose = p(r, {
		"hip": v(0.0, 0.53, 0.33), "hip_rot": v(18, 34, 0), "trunk": v(23, 26, -4), "look": v(-4, 0, 0),
		"foot_r": v(0.24, 0, 0.72), "step_r": v(0, -8, 0), "knee_r": v(0.4, 0, 1), "foot_l": v(-0.30, 0, -0.52), "step_l": v(22, 34, 0), "knee_l": v(-0.4, -0.3, 1),
		"hand_r": v(-0.04, 0.03, 0.635), "aim_r": v(0.1, 1, 0.25), "face_r": v(0, 0, 1), "elbow_r": v(0.5, -1.0, 0), "grip_r": &"spread",
		"hand_l": v(-0.34, 0.02, -0.34), "aim_l": v(-0.6, -0.2, -1), "face_l": v(0, -1, 0), "elbow_l": v(-0.6, 0.8, 0.2), "grip_l": &"fist",
		"expression": &"shout", "stretch_r": 1.30, "size_r": 1.30,
	})
	var held: RigPose = p(drive, {"stretch_r": 1.08, "size_r": 1.16, "hip": v(0, 0.53, 0.35), "hand_r": v(-0.04, 0.02, 0.53)})
	c[&"earth_stomp_and_send:send"] = RigClip.move(&"earth_stomp_and_send:send").key(0, coil).key(0.5, press, HOLD).key(1, drive, HOLD) \
		.key(1.5, held, HOLD).key(2.8, p(held, {"stretch_r": 1.0, "size_r": 1.08, "hip": v(0, 0.54, 0.28), "hand_r": v(-0.05, 0.02, 0.48), "expression": &"fierce"}), SLOW).event(1, &"palm_burst", {"bone": &"hand_r"})


## Signature, Quarry Day. Three stamps, each deeper and wider, then both
## fists into the floor.
static func _signature(c: Dictionary[StringName, RigClip], r: RigPose) -> void:
	var up: RigPose = p(r, {
		"hip": v(-0.10, 0.80, -0.02), "hip_rot": v(-10, 0, 10), "trunk": v(-10, 0, 4), "look": v(8, 0, 0),
		"foot_l": v(-0.26, 0, 0.04), "step_l": v(0, 24, 0), "knee_l": v(-0.6, 0, 1), "foot_r": v(0.34, 0.50, 0.10), "step_r": v(-20, -24, 0), "knee_r": v(0.9, 0.5, 1),
		"hand_l": v(-0.30, -0.06, 0.12), "hand_r": v(0.30, -0.06, 0.12), "aim_l": v(-0.2, 1, 0.2), "aim_r": v(0.2, 1, 0.2),
		"face_l": v(1, 0, 0.2), "face_r": v(-1, 0, 0.2), "elbow_l": v(-1, -0.4, -0.2), "elbow_r": v(1, -0.4, -0.2), "grip_l": &"fist", "grip_r": &"fist", "expression": &"grit", "squash": 1.03,
	})
	var down: RigPose = p(r, {
		"hip": v(0.02, 0.56, 0.0), "hip_rot": v(8, 0, 0), "trunk": v(14, 0, 0), "look": v(6, 0, 0),
		"foot_l": v(-0.42, 0, 0.02), "step_l": v(0, 30, 0), "knee_l": v(-1, 0, 0.7), "foot_r": v(0.46, 0, 0.10), "step_r": v(0, -30, 0), "knee_r": v(1, 0, 0.7),
		"hand_l": v(-0.22, -0.32, 0.06), "hand_r": v(0.22, -0.32, 0.06), "aim_l": v(-0.2, -1, 0.1), "aim_r": v(0.2, -1, 0.1),
		"face_l": v(0, 0, -1), "face_r": v(0, 0, -1), "elbow_l": v(-1, 0.4, -0.3), "elbow_r": v(1, 0.4, -0.3), "grip_l": &"fist", "grip_r": &"fist", "expression": &"shout", "squash": 0.90,
	})
	var up_2: RigPose = p(up.mirrored(), {"foot_l": v(-0.36, 0.62, 0.12), "hip": v(0.10, 0.82, -0.04), "hand_l": v(-0.34, 0.10, 0.10), "hand_r": v(0.34, 0.10, 0.10)})
	var down_2: RigPose = p(down.mirrored(), {"hip": v(-0.02, 0.48, 0.0), "foot_l": v(-0.52, 0, 0.10), "foot_r": v(0.46, 0, 0.02), "trunk": v(18, 0, 0), "squash": 0.88})
	var up_3: RigPose = p(up, {"foot_r": v(0.36, 0.76, 0.14), "hip": v(-0.10, 0.84, -0.08), "trunk": v(-18, 0, 6), "hand_l": v(-0.30, 0.28, 0.04), "hand_r": v(0.30, 0.28, 0.04), "squash": 1.06})
	var down_3: RigPose = p(down, {"hip": v(0.02, 0.40, 0.0), "foot_r": v(0.58, 0, 0.10), "foot_l": v(-0.54, 0, 0.02), "trunk": v(24, 0, 0), "squash": 0.85})
	var raise: RigPose = p(down, {
		"hip": v(0, 0.76, -0.06), "hip_rot": v(-14, 0, 0), "trunk": v(-26, 0, 0), "look": v(-14, 0, 0), "foot_l": v(-0.52, 0, 0.02), "foot_r": v(0.54, 0, 0.06), "step_l": v(18, 26, 0), "step_r": v(18, -26, 0),
		"hand_l": v(-0.08, 0.48, -0.04), "hand_r": v(0.08, 0.48, -0.04), "aim_l": v(0.1, 1, -0.4), "aim_r": v(-0.1, 1, -0.4),
		"face_l": v(0, 0, 1), "face_r": v(0, 0, 1), "elbow_l": v(-1, 0.3, 0.4), "elbow_r": v(1, 0.3, 0.4),
		"expression": &"shout", "squash": 1.10, "stretch_l": 1.1, "stretch_r": 1.1, "size_l": 1.15, "size_r": 1.15,
	})
	var slam: RigPose = p(down, {
		"hip": v(0, 0.36, 0.02), "hip_rot": v(26, 0, 0), "trunk": v(38, 0, 0), "look": v(4, 0, 0),
		"foot_l": v(-0.58, 0, 0.0), "foot_r": v(0.58, 0, 0.0),
		"hand_l": v(0.06, -0.47, 0.16), "hand_r": v(-0.06, -0.47, 0.16), "aim_l": v(0, -1, 0.1), "aim_r": v(0, -1, 0.1),
		"face_l": v(0, 0, -1), "face_r": v(0, 0, -1), "elbow_l": v(-1, 0.3, -0.1), "elbow_r": v(1, 0.3, -0.1),
		"expression": &"shout", "squash": 0.86, "size_l": 1.3, "size_r": 1.3,
	})
	c[&"earth_quarry_day"] = RigClip.move(&"earth_quarry_day").key(0, up).key(0.25, down, HOLD).key(0.375, up_2, HOLD).key(0.5, down_2, HOLD) \
		.key(0.625, up_3, HOLD).key(0.75, down_3, HOLD).key(0.875, raise, HOLD).key(1, slam, HOLD) \
		.key(1.12, p(slam, {"squash": 0.95, "size_l": 1.12, "size_r": 1.12}), HOLD).key(1.24, p(slam, {"squash": 1.0, "size_l": 1.0, "size_r": 1.0}), HOLD) \
		.key(2, p(slam, {"squash": 1.0, "size_l": 1.0, "size_r": 1.0, "look": v(-14, 0, 0), "hip": v(0, 0.39, 0.02), "expression": &"grit"}), SLOW) \
		.key(2.6, p(down, {"hip": v(0, 0.54, 0), "squash": 1.0, "hand_l": v(-0.10, -0.26, 0.16), "hand_r": v(0.10, -0.26, 0.16), "expression": &"fierce"}), SLOW) \
		.event(0.25, &"crack", {"bone": &"foot_r", "size": 0.9}).event(0.5, &"crack", {"bone": &"foot_l", "size": 1.2}) \
		.event(0.75, &"crack", {"bone": &"foot_r", "size": 1.6}).event(1, &"crack", {"ahead": 0.35, "size": 2.4})
