class_name EarthClips
extends ClipSet
## The Stonewright. Body mechanics from Hung Gar: low, rooted stances, the
## horse stance above all, bridge hands and tiger claws, power sent down into
## the ground before it goes out. Chu Gar shapes the close work: elbows
## tucked, short strikes. The choreography is this game's own.


static func ready() -> RigPose:
	# Side-on and sunk: lead claw out as a bridge, rear fist chambered at the hip.
	return p(null, {
		"hip": v(0, 0.70, 0.02), "hip_rot": v(0, -30, 0), "trunk": v(8, 10, 0), "look": v(6, 0, 0),
		"foot_l": v(-0.24, 0, 0.36), "step_l": v(0, -6, 0), "foot_r": v(0.28, 0, -0.28), "step_r": v(0, -64, 0),
		"hand_l": v(0.14, -0.03, 0.45), "elbow_l": v(-0.35, -1, -0.15), "aim_l": v(0.1, 1, 0.35), "face_l": v(0.15, -0.2, 1),
		"hand_r": v(0.0, -0.36, -0.04), "elbow_r": v(0.35, -0.2, -1), "aim_r": v(0, 0, 1), "face_r": v(0, 1, 0),
		"grip_l": &"claw", "grip_r": &"fist", "expression": &"fierce",
	})


static func build() -> Dictionary[StringName, RigClip]:
	var r: RigPose = ready()
	var c: Dictionary[StringName, RigClip] = reactions(r)
	c[&"idle"] = RigClip.timed(&"idle", 80.0, true).key(0, r).key(40, p(r, {
		"hip": v(0, 0.682, 0.02), "trunk": v(10, 10, 0), "hand_l": v(0.14, -0.05, 0.44), "hand_r": v(0.0, -0.37, -0.05)}))
	c[&"run"] = run(r, 9.0, 0.14, 0.07, 0.02, &"fist", 0.8)

	# Guard, Terrace: a stamp, then both forearms up like a wall, elbows in.
	var lift: RigPose = p(r, {"hip": v(0, 0.80, 0), "hip_rot": v(0, -8, 0), "foot_l": v(-0.20, 0.14, 0.24), "step_l": v(-10, 0, 0),
		"hand_l": v(0.10, -0.26, 0.24), "hand_r": v(-0.10, -0.26, 0.22), "grip_l": &"fist"})
	var wall: RigPose = p(r, {
		"hip": v(0, 0.66, 0.02), "hip_rot": v(0, 0, 0), "trunk": v(10, 0, 0), "look": v(10, 0, 0),
		"foot_l": v(-0.34, 0, 0.10), "step_l": v(0, 26, 0), "foot_r": v(0.34, 0, -0.06), "step_r": v(0, -26, 0),
		"hand_l": v(0.12, -0.02, 0.28), "aim_l": v(0, 1, 0.1), "face_l": v(0.2, 0, -1), "elbow_l": v(-0.2, -1, 0.1),
		"hand_r": v(-0.12, -0.02, 0.28), "aim_r": v(0, 1, 0.1), "face_r": v(-0.2, 0, -1), "elbow_r": v(0.2, -1, 0.1),
		"grip_l": &"fist", "grip_r": &"fist",
	})
	c[&"guard"] = RigClip.timed(&"guard", 10.0).key(0, lift).key(5, wall, DROP).event(5, &"dust", {"bone": &"foot_l", "size": 0.7})

	# Mobility, Ground Swell: drop low and ride it, lead foot sliding.
	var crouch: RigPose = p(r, {"hip": v(0, 0.60, -0.06), "trunk": v(24, 8, 0), "hand_l": v(0.10, -0.34, 0.24), "hand_r": v(0.0, -0.36, -0.10)})
	var slide: RigPose = p(r, {
		"hip": v(0, 0.50, 0.04), "hip_rot": v(6, -40, 0), "trunk": v(22, 14, 0), "look": v(8, 0, 0),
		"foot_l": v(-0.10, 0, 0.66), "step_l": v(-8, -10, 0), "foot_r": v(0.20, 0, -0.30), "step_r": v(40, -70, 0),
		"hand_l": v(0.10, -0.42, 0.34), "aim_l": v(0, -0.2, 1), "face_l": v(0, -1, 0), "elbow_l": v(-1, -0.2, -0.2),
		"hand_r": v(0.12, -0.20, -0.34), "aim_r": v(0.3, -0.2, -1), "face_r": v(0, -1, 0), "elbow_r": v(1, 0.4, -0.6),
		"grip_l": &"palm", "grip_r": &"palm",
	})
	c[&"dash"] = RigClip.timed(&"dash", 22.0).key(0, crouch).key(5, slide, SNAP).key(16, p(slide, {"hip": v(0, 0.53, 0.04)}), LINEAR).key(22, r, SLOW) \
		.event(2, &"swell")

	# Light, Mason's Three. A heel tap pops a cobble up beside the body; a
	# short bridge hand on the same side drives it. Lead side first, then the
	# rear, then both. Elbows stay tucked, and the hips drop a little more
	# each time.
	var tap_up: RigPose = p(r, {"hip": v(0, 0.74, -0.02), "hip_rot": v(0, -34, 0), "trunk": v(4, 12, 0),
		"foot_l": v(-0.26, 0.03, 0.34), "step_l": v(28, -6, 0), "hand_r": v(0.0, -0.36, -0.06),
		"hand_l": v(0.06, -0.20, 0.16), "elbow_l": v(-0.5, -0.6, -0.8), "aim_l": v(0, 0.1, 1), "face_l": v(1, 0, 0), "grip_l": &"fist"})
	var tap_down: RigPose = p(tap_up, {"hip": v(0, 0.69, 0), "hip_rot": v(0, -38, 0), "trunk": v(6, 18, 0),
		"foot_l": v(-0.26, 0, 0.34), "step_l": v(0, -6, 0), "hand_l": v(0.04, -0.22, 0.10)})
	var drive_lead: RigPose = p(r, {
		"hip": v(0, 0.66, 0.07), "hip_rot": v(0, -46, 0), "trunk": v(9, -16, 0), "look": v(4, 0, 0),
		"hand_l": v(-0.02, -0.07, 0.50), "aim_l": v(0, 0.1, 1), "face_l": v(1, 0, 0), "elbow_l": v(-0.3, -1, -0.2), "grip_l": &"fist",
		"hand_r": v(-0.04, -0.34, -0.10), "elbow_r": v(0.4, -0.1, -1),
		"foot_r": v(0.28, 0, -0.30), "step_r": v(16, -52, 0), "expression": &"shout", "stretch_l": 1.22,
	})
	c[&"earth_masons_three"] = RigClip.move(&"earth_masons_three").key(0, tap_up).key(0.5, tap_down, HOLD).key(1, drive_lead, HOLD) \
		.key(2, p(drive_lead, {"stretch_l": 1.0, "hand_l": v(-0.02, -0.07, 0.47), "expression": &"fierce"}), HOLD).key(3, r, SLOW) \
		.event(0.5, &"cobble_pop", {"side": -1.0}).event(0.5, &"dust", {"bone": &"foot_l", "size": 0.8}).event(1, &"cobble_trail", {"side": -1.0})

	# The second: the rear heel, and the rear hand thrown across as the hips
	# come square.
	var tap2_up: RigPose = p(r, {"hip": v(0, 0.72, 0), "hip_rot": v(0, -24, 0), "trunk": v(6, -4, 0),
		"foot_r": v(0.30, 0.03, -0.20), "step_r": v(26, -50, 0), "hand_r": v(0.02, -0.32, -0.12), "elbow_r": v(0.5, -0.2, -1),
		"hand_l": v(0.12, -0.08, 0.40)})
	var tap2_down: RigPose = p(tap2_up, {"hip": v(0, 0.68, 0), "hip_rot": v(0, -30, 0), "trunk": v(8, -12, 0),
		"foot_r": v(0.30, 0, -0.20), "step_r": v(0, -50, 0), "hand_r": v(0.04, -0.34, -0.16)})
	var drive_rear: RigPose = p(r, {
		"hip": v(0, 0.64, 0.08), "hip_rot": v(0, 14, 0), "trunk": v(10, 16, 0), "look": v(4, 0, 0),
		"hand_r": v(0.0, -0.08, 0.50), "aim_r": v(0, 0.1, 1), "face_r": v(-1, 0, 0), "elbow_r": v(0.3, -1, -0.2),
		"hand_l": v(0.08, -0.28, 0.06), "aim_l": v(0.2, 0.9, 0.3), "face_l": v(1, 0, 0.3), "elbow_l": v(-0.6, -0.7, -0.5),
		"foot_r": v(0.28, 0, -0.26), "step_r": v(18, -36, 0), "expression": &"shout", "stretch_r": 1.22,
	})
	c[&"earth_masons_three:2"] = RigClip.move(&"earth_masons_three:2").key(0, tap2_up).key(0.5, tap2_down, HOLD).key(1, drive_rear, HOLD) \
		.key(2, p(drive_rear, {"stretch_r": 1.0, "hand_r": v(0.0, -0.08, 0.47), "expression": &"fierce"}), HOLD).key(3, r, SLOW) \
		.event(0.5, &"cobble_pop", {"side": 1.0}).event(0.5, &"dust", {"bone": &"foot_r", "size": 0.8}).event(1, &"cobble_trail", {"side": 1.0})

	# The third: square on, both heels, both bridges.
	var hop: RigPose = p(r, {"hip": v(0, 0.80, 0), "hip_rot": v(0, 0, 0), "trunk": v(0, 0, 0),
		"foot_l": v(-0.30, 0.05, 0.08), "step_l": v(10, 22, 0), "foot_r": v(0.30, 0.05, -0.02), "step_r": v(10, -22, 0),
		"hand_l": v(0.06, -0.24, 0.02), "hand_r": v(-0.06, -0.24, 0.02), "grip_l": &"fist", "aim_l": v(0, 0, 1), "face_l": v(0, 1, 0),
		"elbow_l": v(-0.5, -0.2, -1), "elbow_r": v(0.5, -0.2, -1)})
	var sit: RigPose = p(hop, {"hip": v(0, 0.60, 0), "trunk": v(10, 0, 0), "foot_l": v(-0.36, 0, 0.08), "step_l": v(0, 22, 0),
		"foot_r": v(0.36, 0, -0.02), "step_r": v(0, -22, 0), "hand_l": v(0.06, -0.30, -0.08), "hand_r": v(-0.06, -0.30, -0.08), "squash": 0.95})
	var both: RigPose = p(sit, {
		"hip": v(0, 0.58, 0.06), "trunk": v(14, 0, 0),
		"hand_l": v(-0.02, -0.08, 0.48), "hand_r": v(0.02, -0.08, 0.48), "aim_l": v(0, 0.1, 1), "aim_r": v(0, 0.1, 1),
		"face_l": v(1, 0, 0), "face_r": v(-1, 0, 0), "elbow_l": v(-0.4, -1, -0.2), "elbow_r": v(0.4, -1, -0.2),
		"expression": &"shout", "stretch_l": 1.2, "stretch_r": 1.2, "squash": 1.0,
	})
	c[&"earth_masons_three:3"] = RigClip.move(&"earth_masons_three:3").key(0, hop).key(0.5, sit, HOLD).key(1, both, HOLD) \
		.key(2, p(both, {"stretch_l": 1.0, "stretch_r": 1.0, "expression": &"fierce"}), HOLD).key(3, r, SLOW) \
		.event(0.5, &"cobble_pop", {"side": -1.0}).event(0.5, &"cobble_pop", {"side": 1.0}) \
		.event(0.5, &"dust", {"bone": &"foot_l", "size": 0.7}).event(0.5, &"dust", {"bone": &"foot_r", "size": 0.7}) \
		.event(1, &"cobble_trail", {"side": -1.0}).event(1, &"cobble_trail", {"side": 1.0})

	# Heavy, Heave the Lintel. Sink into horse stance, scoop low with both
	# claws, and rip the stone up to shoulder height.
	var horse: RigPose = p(r, {
		"hip": v(0, 0.70, 0), "hip_rot": v(0, 0, 0), "trunk": v(4, 0, 0), "look": v(8, 0, 0),
		"foot_l": v(-0.38, 0, 0.04), "step_l": v(0, 24, 0), "foot_r": v(0.38, 0, 0.04), "step_r": v(0, -24, 0),
		"hand_l": v(0.04, -0.18, 0.26), "hand_r": v(-0.04, -0.18, 0.26), "aim_l": v(0.3, 0.2, 1), "aim_r": v(-0.3, 0.2, 1),
		"face_l": v(0, -1, 0), "face_r": v(0, -1, 0), "elbow_l": v(-1, -0.4, -0.2), "elbow_r": v(1, -0.4, -0.2),
		"grip_l": &"claw", "grip_r": &"claw",
	})
	var scoop: RigPose = p(horse, {
		"hip": v(0, 0.50, -0.04), "hip_rot": v(14, 0, 0), "trunk": v(30, 0, 0), "look": v(16, 0, 0),
		"foot_l": v(-0.42, 0, 0.04), "foot_r": v(0.42, 0, 0.04),
		"hand_l": v(0.10, -0.47, 0.16), "hand_r": v(-0.10, -0.47, 0.16), "aim_l": v(0.2, -0.6, 0.8), "aim_r": v(-0.2, -0.6, 0.8),
		"face_l": v(0.3, 0.6, 0.7), "face_r": v(-0.3, 0.6, 0.7), "elbow_l": v(-1, 0.1, -0.3), "elbow_r": v(1, 0.1, -0.3), "squash": 0.94,
	})
	var grip: RigPose = p(scoop, {"hip": v(0, 0.47, -0.05), "trunk": v(34, 0, 0), "hand_l": v(0.12, -0.49, 0.18), "hand_r": v(-0.12, -0.49, 0.18), "expression": &"shout"})
	var heave: RigPose = p(horse, {
		"hip": v(0, 0.76, 0.02), "hip_rot": v(-6, 0, 0), "trunk": v(-14, 0, 0), "look": v(-4, 0, 0),
		"hand_l": v(0.02, 0.16, 0.42), "hand_r": v(-0.02, 0.16, 0.42), "aim_l": v(0.1, 0.5, 0.9), "aim_r": v(-0.1, 0.5, 0.9),
		"face_l": v(0, 1, -0.3), "face_r": v(0, 1, -0.3), "elbow_l": v(-0.8, -0.8, 0), "elbow_r": v(0.8, -0.8, 0),
		"expression": &"shout", "stretch_l": 1.18, "stretch_r": 1.18, "squash": 1.05,
	})
	var held: RigPose = p(heave, {"hip": v(0, 0.72, 0.02), "trunk": v(-8, 0, 0), "hand_l": v(0.02, 0.12, 0.40), "hand_r": v(-0.02, 0.12, 0.40),
		"stretch_l": 1.0, "stretch_r": 1.0, "squash": 1.0})
	c[&"earth_heave_the_lintel"] = RigClip.move(&"earth_heave_the_lintel").key(0, horse).key(0.6, scoop, SLOW).key(0.8, grip, SLOW) \
		.key(1, heave, HOLD).key(2, held, HOLD).key(2.5, p(held, {"hand_l": v(0.04, -0.10, 0.34), "hand_r": v(-0.04, -0.10, 0.34), "expression": &"fierce"}), SLOW) \
		.key(3, r, SLOW).event(0.6, &"crack", {"ahead": 0.5, "size": 0.7}).event(0.8, &"dust", {"ahead": 0.5, "size": 0.8})

	# Special, Stomp and Send. First press: the knee comes high and the heel
	# goes down like a pile driver.
	var knee: RigPose = p(r, {
		"hip": v(-0.05, 0.86, 0), "hip_rot": v(0, -10, 6), "trunk": v(-6, 0, 0), "look": v(4, 0, 0),
		"foot_l": v(-0.22, 0, 0.02), "step_l": v(0, 20, 0), "foot_r": v(0.16, 0.56, 0.20), "step_r": v(-14, -10, 0), "knee_r": v(0.3, 0.3, 1),
		"hand_l": v(-0.16, 0.14, 0.14), "hand_r": v(0.16, 0.14, 0.14), "aim_l": v(0, 1, 0), "aim_r": v(0, 1, 0),
		"face_l": v(1, 0, 0), "face_r": v(-1, 0, 0), "elbow_l": v(-1, -0.4, 0), "elbow_r": v(1, -0.4, 0), "grip_l": &"fist", "grip_r": &"fist",
	})
	var stamp: RigPose = p(horse, {
		"hip": v(0.04, 0.58, 0.04), "trunk": v(10, 0, 0), "look": v(10, 0, 0),
		"foot_l": v(-0.36, 0, 0.0), "foot_r": v(0.36, 0, 0.16),
		"hand_l": v(-0.06, -0.34, 0.16), "hand_r": v(0.06, -0.34, 0.16), "aim_l": v(0, -1, 0.2), "aim_r": v(0, -1, 0.2),
		"face_l": v(0, 0, -1), "face_r": v(0, 0, -1), "elbow_l": v(-1, 0.2, -0.2), "elbow_r": v(1, 0.2, -0.2),
		"grip_l": &"fist", "grip_r": &"fist", "expression": &"shout", "squash": 0.92,
	})
	c[&"earth_stomp_and_send"] = RigClip.move(&"earth_stomp_and_send") \
		.key(0, p(r, {"hip": v(-0.03, 0.80, 0), "foot_r": v(0.20, 0.22, 0.0), "step_r": v(20, -30, 0), "hand_l": v(0.0, -0.10, 0.24), "hand_r": v(0.04, -0.16, 0.10)})) \
		.key(0.67, knee, SNAP).key(1, stamp, HOLD).key(2, p(stamp, {"squash": 1.0, "hip": v(0.04, 0.60, 0.04)}), HOLD).key(3, p(stamp, {"squash": 1.0, "hip": v(0.03, 0.66, 0.03), "expression": &"fierce"}), SLOW) \
		.event(1, &"crack", {"bone": &"foot_r", "size": 1.2})

	# Second press: step through and drive a palm into the standing rock.
	var coil: RigPose = p(r, {
		"hip": v(0, 0.70, -0.06), "hip_rot": v(0, -52, 0), "trunk": v(6, -20, 0),
		"hand_r": v(0.02, -0.24, -0.10), "aim_r": v(0.2, 0.9, 0.3), "face_r": v(0, 0, 1), "elbow_r": v(0.6, -0.4, -1), "grip_r": &"palm",
		"hand_l": v(0.20, -0.10, 0.36),
	})
	var drive: RigPose = p(r, {
		"hip": v(0, 0.66, 0.14), "hip_rot": v(0, 30, 0), "trunk": v(12, 14, 0),
		"foot_l": v(-0.20, 0, 0.46), "step_l": v(0, 0, 0), "foot_r": v(0.24, 0, -0.46), "step_r": v(22, -30, 0),
		"hand_r": v(-0.18, -0.06, 0.50), "aim_r": v(0, 1, 0.15), "face_r": v(0, 0, 1), "elbow_r": v(0.5, -0.8, -0.3), "grip_r": &"palm",
		"hand_l": v(0.06, -0.36, -0.06), "aim_l": v(0, 0, 1), "face_l": v(0, 1, 0), "elbow_l": v(-0.4, -0.2, -1), "grip_l": &"fist",
		"expression": &"shout", "stretch_r": 1.25,
	})
	c[&"earth_stomp_and_send:send"] = RigClip.move(&"earth_stomp_and_send:send").key(0, coil).key(1, drive, HOLD) \
		.key(2, p(drive, {"stretch_r": 1.0, "expression": &"fierce"}), HOLD).key(3, r, SLOW).event(1, &"palm_burst", {"bone": &"hand_r"})

	# Signature, Quarry Day. Three stamps, each deeper, then both fists into
	# the floor.
	var up_r: RigPose = p(knee, {"foot_r": v(0.22, 0.34, 0.06), "hand_l": v(-0.10, -0.10, 0.16), "hand_r": v(0.10, -0.10, 0.16), "hip": v(-0.05, 0.84, 0)})
	var down_r: RigPose = p(stamp, {"hip": v(0.04, 0.68, 0.0), "foot_r": v(0.38, 0, 0.04)})
	var up_l: RigPose = up_r.mirrored()
	up_l = p(up_l, {"foot_l": v(-0.22, 0.46, 0.08), "hand_l": v(-0.14, 0.04, 0.14), "hand_r": v(0.14, 0.04, 0.14)})
	var down_l: RigPose = p(stamp.mirrored(), {"hip": v(-0.04, 0.60, 0.0), "foot_l": v(-0.40, 0, 0.04)})
	var up_r2: RigPose = p(knee, {"hip": v(-0.05, 0.88, 0), "hand_l": v(-0.20, 0.24, 0.10), "hand_r": v(0.20, 0.24, 0.10)})
	var down_r2: RigPose = p(stamp, {"hip": v(0.04, 0.52, 0.0), "foot_r": v(0.44, 0, 0.04), "foot_l": v(-0.40, 0, 0.0)})
	var raise: RigPose = p(horse, {
		"hip": v(0, 0.78, -0.04), "hip_rot": v(-10, 0, 0), "trunk": v(-22, 0, 0), "look": v(-12, 0, 0),
		"hand_l": v(-0.06, 0.46, 0.02), "hand_r": v(0.06, 0.46, 0.02), "aim_l": v(0, 1, -0.2), "aim_r": v(0, 1, -0.2),
		"face_l": v(0, 0, 1), "face_r": v(0, 0, 1), "elbow_l": v(-1, 0.3, 0.2), "elbow_r": v(1, 0.3, 0.2),
		"grip_l": &"fist", "grip_r": &"fist", "expression": &"shout", "squash": 1.06,
	})
	var slam: RigPose = p(horse, {
		"hip": v(0, 0.40, 0.02), "hip_rot": v(26, 0, 0), "trunk": v(34, 0, 0), "look": v(10, 0, 0),
		"foot_l": v(-0.44, 0, 0.0), "foot_r": v(0.44, 0, 0.0),
		"hand_l": v(0.08, -0.49, 0.10), "hand_r": v(-0.08, -0.49, 0.10), "aim_l": v(0, -1, 0.1), "aim_r": v(0, -1, 0.1),
		"face_l": v(0, 0, -1), "face_r": v(0, 0, -1), "elbow_l": v(-1, 0.3, -0.1), "elbow_r": v(1, 0.3, -0.1),
		"grip_l": &"fist", "grip_r": &"fist", "expression": &"shout", "squash": 0.9,
	})
	c[&"earth_quarry_day"] = RigClip.move(&"earth_quarry_day").key(0, up_r).key(0.25, down_r, HOLD).key(0.375, up_l, HOLD).key(0.5, down_l, HOLD) \
		.key(0.625, up_r2, HOLD).key(0.75, down_r2, HOLD).key(0.875, raise, HOLD).key(1, slam, HOLD) \
		.key(1.12, p(slam, {"squash": 1.0}), HOLD).key(2, p(slam, {"squash": 1.0, "look": v(-10, 0, 0), "hip": v(0, 0.42, 0.02)}), SLOW) \
		.key(2.5, p(horse, {"hip": v(0, 0.62, 0), "grip_l": &"fist", "grip_r": &"fist", "hand_l": v(0.0, -0.30, 0.16), "hand_r": v(0.0, -0.30, 0.16)}), SLOW).key(3, r, SLOW) \
		.event(0.25, &"crack", {"bone": &"foot_r", "size": 0.9}).event(0.5, &"crack", {"bone": &"foot_l", "size": 1.2}) \
		.event(0.75, &"crack", {"bone": &"foot_r", "size": 1.6}).event(1, &"crack", {"ahead": 0.35, "size": 2.4})
	return c
