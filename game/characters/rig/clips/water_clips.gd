class_name WaterClips
extends ClipSet
## The Tidewright. Body mechanics from Yang tai chi: a long low stance, the
## weight poured from leg to leg, every arm movement a circle drawn by the
## waist, and the end of one the beginning of the next. The heavy and the
## signature borrow the sudden release that Chen style keeps. The
## choreography is this game's own.
##
## Two rules hold it together. A hand never goes back the way it came: it
## comes round. And while one hand goes out, the other is already on its way
## in, so there is always a next blow half made.


static func ready() -> RigPose:
	# A long lunge: the weight poured in over the front knee, the back leg
	# stretched out behind, the body leaning in after an open palm held at the
	# height of the chest. The other hand is closed at the waist.
	return p(null, {
		"hip": v(0.0, 0.60, 0.15), "hip_rot": v(13, -36, 0), "trunk": v(14, 12, 0), "look": v(6, 0, 0),
		"foot_l": v(-0.16, 0, 0.48), "step_l": v(0, 4, 0), "knee_l": v(-0.35, 0, 1),
		"foot_r": v(0.21, 0, -0.46), "step_r": v(0, -54, 0), "knee_r": v(0.8, 0, 0.7),
		"hand_l": v(0.03, -0.10, 0.48), "elbow_l": v(-0.9, -0.7, 0), "aim_l": v(0.1, 1, 0.45), "face_l": v(0.2, -0.1, 1),
		"hand_r": v(0.03, -0.30, 0.09), "elbow_r": v(0.9, 0.1, -0.7), "aim_r": v(-0.35, 0.1, 1), "face_r": v(-0.3, 1, 0),
		"grip_l": &"palm", "grip_r": &"fist", "expression": &"calm",
	})


static func stride() -> RigStride:
	var s := RigStride.new()
	s.step = PackedFloat32Array([0.42, 0.74, 1.26, 1.62])
	s.down = PackedFloat32Array([0.70, 0.60, 0.39, 0.33])
	s.width = PackedFloat32Array([0.15, 0.13, 0.10, 0.085])
	s.lift = PackedFloat32Array([0.05, 0.07, 0.12, 0.16])
	s.kick = PackedFloat32Array([10.0, 18.0, 38.0, 52.0])
	s.push = PackedFloat32Array([18.0, 32.0, 48.0, 56.0])
	s.toes_out = 7.0
	return s


static func build() -> Dictionary[StringName, RigClip]:
	var r: RigPose = ready()
	var c: Dictionary[StringName, RigClip] = reactions(r)
	c[&"idle"] = _idle(r)
	c[&"run"] = _glide(r)
	c[&"guard"] = _guard(r)
	# Found under either name: the shared dash's, or the trade's own.
	c[&"dash"] = _dash(r)
	c[&"water_slipstream"] = c[&"dash"]
	_light(c, r)
	_heavy(c, r)
	_special(c, r)
	_signature(c, r)
	# Until the trade has its signature it has the shared one, in this body.
	c[&"slot_signature"] = c[&"water_high_water"]
	_struck(c, r)
	WaterScenes.add(c, r)
	return c


## The weight ebbs off the front knee and pours back over it while the lead
## palm goes once round a level circle and the waist hand answers it.
static func _idle(r: RigPose) -> RigClip:
	var ebb: RigPose = p(r, {"hip": v(0.02, 0.595, 0.07), "hip_rot": v(10, -42, 0), "trunk": v(12, 14, 0), "hand_l": v(0.05, -0.07, 0.38), "hand_r": v(0.02, -0.28, 0.14)})
	var turn: RigPose = p(r, {"hip": v(0.0, 0.585, 0.10), "hip_rot": v(12, -33, 0), "trunk": v(13, 8, 0), "hand_l": v(-0.06, -0.11, 0.39), "hand_r": v(0.09, -0.28, 0.12)})
	var pour: RigPose = p(r, {"hip": v(-0.02, 0.590, 0.17), "hip_rot": v(14, -29, 0), "trunk": v(15, 6, 0), "hand_l": v(-0.07, -0.13, 0.45), "hand_r": v(0.10, -0.31, 0.04)})
	return RigClip.timed(&"idle", 60.0, true).key(0, r).key(15, ebb).key(30, turn).key(45, pour)


## Running, the body stands up out of the hips and the arms trail in one soft
## curve, swaying with the waist and never pumping.
static func _glide(_r: RigPose) -> RigClip:
	var reach: RigPose = p(null, {
		"hip": v(0.0, 0.775, 0), "hip_rot": v(8, 14, 0), "trunk": v(6, -28, 0), "look": v(2, 0, 0),
		"foot_r": v(0.10, 0.02, 0.50), "step_r": v(-18, -6, 0), "foot_l": v(-0.10, 0.06, -0.52), "step_l": v(52, 6, 0),
		"hand_l": v(-0.12, -0.24, 0.32), "elbow_l": v(-1, -0.3, -0.2), "aim_l": v(0.3, -0.1, 1), "face_l": v(0.2, -1, 0),
		"hand_r": v(0.24, -0.28, -0.28), "elbow_r": v(1, 0.2, 0.1), "aim_r": v(0.5, -0.4, -1), "face_r": v(0.2, -1, 0.3),
		"grip_l": &"palm", "grip_r": &"palm", "expression": &"calm",
	})
	var over: RigPose = p(reach, {
		"hip": v(0.02, 0.755, 0), "hip_rot": v(9, 5, 0), "trunk": v(7, -10, 0),
		"foot_r": v(0.10, 0, 0.18), "step_r": v(0, -6, 0), "foot_l": v(-0.10, 0.18, -0.36), "step_l": v(52, 6, 0),
		"hand_l": v(-0.20, -0.28, 0.22), "hand_r": v(0.26, -0.33, -0.14),
	})
	var passing: RigPose = p(reach, {
		"hip": v(0.03, 0.765, 0), "hip_rot": v(9, -4, 0), "trunk": v(7, 9, 0),
		"foot_r": v(0.10, 0, -0.12), "step_r": v(10, -6, 0), "foot_l": v(-0.10, 0.14, 0.10), "step_l": v(20, 6, 0),
		"hand_l": v(-0.26, -0.32, 0.04), "hand_r": v(0.24, -0.32, 0.06), "aim_l": v(-0.2, -0.5, 0.8), "aim_r": v(0.2, -0.5, 0.8),
	})
	var open: RigPose = p(reach, {
		"hip": v(0.02, 0.785, 0), "hip_rot": v(8, -11, 0), "trunk": v(6, 22, 0),
		"foot_r": v(0.10, 0.03, -0.42), "step_r": v(44, -6, 0), "foot_l": v(-0.10, 0.08, 0.40), "step_l": v(-10, 6, 0),
		"hand_l": v(-0.27, -0.30, -0.16), "hand_r": v(0.17, -0.27, 0.23), "aim_l": v(-0.5, -0.4, -0.6), "aim_r": v(-0.2, -0.2, 1),
	})
	var c: RigClip = RigClip.timed(&"run", 40.0, true)
	var seq: Array[RigPose] = [reach, over, passing, open]
	for i: int in 4:
		c.key(i * 5.0, seq[i], FLOW)
		c.key(20.0 + i * 5.0, seq[i].mirrored(), FLOW)
	return c.event(5.0, &"step", {"bone": &"foot_r"}).event(25.0, &"step", {"bone": &"foot_l"})


## Guard, Turn the Current. The round forearm comes up to meet the blow and
## the waist is already turning it past. Held, the arms go on circling.
static func _guard(r: RigPose) -> RigClip:
	var scoop: RigPose = p(r, {
		"hip": v(0.02, 0.620, 0.01), "hip_rot": v(0, -14, 0), "trunk": v(4, -4, 0),
		"hand_l": v(0.04, -0.24, 0.30), "aim_l": v(0.8, 0.0, 0.5), "face_l": v(0, 0.6, -0.8), "hand_r": v(0.02, -0.16, 0.26), "grip_r": &"palm",
	})
	var meet: RigPose = p(r, {
		"hip": v(0.02, 0.605, -0.07), "hip_rot": v(-2, -38, 0), "trunk": v(4, -8, 0), "look": v(4, 0, 0),
		"hand_l": v(0.20, 0.0, 0.34), "elbow_l": v(-1, -0.25, 0.3), "aim_l": v(1, 0.12, 0.1), "face_l": v(0, 0, -1),
		"hand_r": v(-0.06, -0.12, 0.27), "elbow_r": v(1, -0.5, 0), "aim_r": v(-0.5, 0.8, 0.5), "face_r": v(-0.2, 0.1, 1),
		"grip_l": &"palm", "grip_r": &"palm", "expression": &"fierce",
	})
	var c: RigClip = RigClip.timed(&"guard", 245.0).key(0, scoop).key(5, meet, FLOW)
	var round_: Array[RigPose] = [
		p(meet, {"hip_rot": v(-2, -46, 0), "hand_l": v(0.24, 0.05, 0.31), "hand_r": v(-0.02, -0.16, 0.25)}),
		p(meet, {"hip": v(0.01, 0.605, -0.03), "hip_rot": v(-1, -40, 0), "hand_l": v(0.19, 0.07, 0.35), "hand_r": v(-0.07, -0.17, 0.30)}),
		p(meet, {"hip": v(0.0, 0.605, -0.01), "hip_rot": v(-1, -31, 0), "hand_l": v(0.15, 0.03, 0.38), "hand_r": v(-0.10, -0.12, 0.31)}),
		meet,
	]
	for i: int in 16:
		c.key(20.0 + i * 15.0, round_[i % 4], FLOW)
	return c


## Mobility, Slipstream. A lean, one foot leads, and the body is drawn along
## behind it over the wet: long, side-on, the arms left behind like sleeves
## in a stream. It comes out already running.
static func _dash(r: RigPose) -> RigClip:
	var lean: RigPose = p(r, {
		"hip": v(0, 0.68, 0.04), "hip_rot": v(8, -34, 0), "trunk": v(12, 4, 0),
		"hand_l": v(0.0, -0.20, 0.36), "hand_r": v(0.18, -0.30, -0.06), "aim_l": v(0.1, -0.1, 1), "face_l": v(0, -1, 0), "grip_r": &"palm",
	})
	var ride: RigPose = p(r, {
		"hip": v(0.02, 0.57, -0.04), "hip_rot": v(-6, -58, 0), "trunk": v(-8, 8, 0), "look": v(4, 0, 0),
		"foot_l": v(-0.08, 0, 0.60), "step_l": v(-8, -8, 0), "knee_l": v(-0.2, 0.6, 1), "foot_r": v(0.19, 0, -0.46), "step_r": v(22, -56, 0), "knee_r": v(0.8, 0, 0.7),
		"hand_l": v(-0.16, -0.12, 0.40), "elbow_l": v(-1, -0.3, 0), "aim_l": v(0, 0.2, 1), "face_l": v(0, -1, 0),
		"hand_r": v(0.26, 0.04, -0.36), "elbow_r": v(0.8, -0.5, 0.1), "aim_r": v(0.4, 0.0, -1), "face_r": v(0.1, -1, 0),
		"grip_l": &"palm", "grip_r": &"palm", "expression": &"calm",
	})
	var out: RigPose = p(ride, {
		"foot_l": r.foot_l, "step_l": r.step_l, "foot_r": r.foot_r, "step_r": r.step_r, "hip": v(0.01, 0.63, 0.06), "hip_rot": v(8, -34, 0), "trunk": v(6, 0, 0),
		"hand_l": v(-0.20, -0.24, 0.28), "hand_r": v(0.28, -0.14, -0.30),
	})
	return RigClip.timed(&"dash", 20.0).key(0, lean).key(6, ride, FLOW).key(13, p(ride, {"hip": v(0.02, 0.585, 0.0), "hand_r": v(0.28, -0.02, -0.35), "hand_l": v(-0.19, -0.16, 0.37)}), FLOW).key(20, out, FLOW)


## Light, Running Line. Three circles from the waist. The rear hand comes
## round low and sweeps out; it carries on across the body and winds the lead
## hand up for the second; that one winds the whole back for the third, which
## goes out like a line cast and is hauled in again.
static func _light(c: Dictionary[StringName, RigClip], r: RigPose) -> void:
	var dip: RigPose = p(r, {
		"hip": v(0.05, 0.615, -0.07), "hip_rot": v(-2, -50, 0), "trunk": v(2, -14, 2),
		"hand_r": v(0.20, -0.32, -0.18), "elbow_r": v(1, 0.1, -0.5), "aim_r": v(0.3, -0.8, -0.3), "face_r": v(0, -0.4, -1),
		"hand_l": v(0.08, 0.02, 0.42), "grip_r": &"loose",
	})
	var swing: RigPose = p(dip, {
		"hip": v(0.03, 0.610, 0.03), "hip_rot": v(2, -26, 0), "trunk": v(4, -10, 0),
		"hand_r": v(0.38, -0.12, 0.10), "elbow_r": v(0.8, -0.8, -0.2), "aim_r": v(1, 0, 0.5), "face_r": v(0.2, -1, 0.3),
		"hand_l": v(0.02, -0.14, 0.36),
	})
	var cast: RigPose = p(r, {
		"hip": v(-0.03, 0.605, 0.16), "hip_rot": v(8, 14, 0), "trunk": v(8, 22, -3), "look": v(2, 0, 0),
		"foot_l": v(-0.16, 0, 0.48), "step_l": v(0, 6, 0), "foot_r": v(0.21, 0, -0.46), "step_r": v(26, -36, 0), "knee_r": v(0.5, 0, 1),
		"hand_r": v(0.03, 0.03, 0.50), "elbow_r": v(0.9, -0.6, 0), "aim_r": v(-0.1, 0.05, 1), "face_r": v(-0.4, -1, 0),
		"hand_l": v(-0.16, -0.32, 0.05), "elbow_l": v(-1, 0.1, -0.5), "aim_l": v(0.2, -0.3, 1), "face_l": v(0.1, -1, 0),
		"grip_l": &"palm", "grip_r": &"palm", "expression": &"fierce",
	})
	var past: RigPose = p(cast, {
		"hip": v(-0.04, 0.607, 0.17), "hip_rot": v(6, 24, 0), "trunk": v(7, 28, -2),
		"hand_r": v(-0.18, -0.04, 0.42), "aim_r": v(-0.7, 0, 0.8), "hand_l": v(-0.24, -0.28, -0.08),
	})
	c[&"water_running_line"] = RigClip.move(&"water_running_line").key(0, dip).key(0.55, swing).key(1, cast, HIT).key(1.9, past).home(r, 0.45)

	var wind: RigPose = p(past, {
		"hip": v(-0.04, 0.595, 0.13), "hip_rot": v(4, 30, 0), "trunk": v(5, 30, -2),
		"hand_r": v(-0.22, -0.14, 0.34), "hand_l": v(-0.34, -0.20, -0.12), "elbow_l": v(-0.8, -0.2, -0.8), "aim_l": v(-0.9, -0.2, -0.3), "face_l": v(-0.2, -1, 0.2),
	})
	var swing_2: RigPose = p(wind, {
		"hip": v(-0.01, 0.600, 0.12), "hip_rot": v(4, 6, 0), "trunk": v(6, 12, 0),
		"hand_l": v(-0.40, -0.03, 0.18), "aim_l": v(-0.8, 0.1, 0.7), "hand_r": v(-0.04, -0.26, 0.28), "aim_r": v(-0.4, -0.2, 1),
	})
	var sweep: RigPose = p(cast, {
		"hip": v(0.03, 0.605, 0.15), "hip_rot": v(5, -40, 0), "trunk": v(7, -18, 3),
		"step_r": v(12, -48, 0),
		"hand_l": v(-0.02, 0.05, 0.50), "elbow_l": v(-0.9, -0.6, 0), "aim_l": v(0.1, 0.05, 1), "face_l": v(0.4, -1, 0),
		"hand_r": v(0.16, -0.32, 0.02), "elbow_r": v(1, 0.1, -0.5), "aim_r": v(-0.2, -0.3, 1), "face_r": v(-0.1, -1, 0),
	})
	var past_2: RigPose = p(sweep, {
		"hip": v(0.04, 0.600, 0.09), "hip_rot": v(3, -52, 0), "trunk": v(5, -24, 3),
		"hand_l": v(0.18, -0.02, 0.43), "aim_l": v(0.7, 0, 0.8), "hand_r": v(0.24, -0.26, -0.14),
	})
	c[&"water_running_line:2"] = RigClip.move(&"water_running_line:2").key(0, wind).key(0.55, swing_2).key(1, sweep, HIT).key(1.9, past_2).home(r, 0.45)

	var coil: RigPose = p(r, {
		"hip": v(0.05, 0.575, -0.09), "hip_rot": v(0, -60, 0), "trunk": v(4, -30, 4),
		"hand_r": v(0.28, -0.08, -0.30), "elbow_r": v(1, 0, -0.4), "aim_r": v(0.4, 0.4, -0.6), "face_r": v(0.2, -1, 0),
		"hand_l": v(0.14, 0.02, 0.42), "aim_l": v(0.5, 0.6, 0.6), "grip_r": &"loose", "expression": &"fierce",
	})
	var over: RigPose = p(coil, {
		"hip": v(0.02, 0.590, 0.07), "hip_rot": v(6, -22, 0), "trunk": v(6, -16, 0),
		"hand_r": v(0.26, 0.20, 0.06), "elbow_r": v(1, -0.4, 0), "aim_r": v(0.2, 1, 0.1), "face_r": v(0, 0, 1),
		"hand_l": v(0.04, -0.12, 0.34),
	})
	# The whole line of it: back heel, hips, shoulder, fingertips.
	var snap: RigPose = p(cast, {
		"hip": v(-0.04, 0.570, 0.25), "hip_rot": v(16, 30, 0), "trunk": v(14, 26, -4), "look": v(0, 0, 0),
		"foot_l": v(-0.17, 0, 0.62), "foot_r": v(0.21, 0, -0.46), "step_r": v(34, -24, 0),
		"hand_r": v(-0.02, 0.05, 0.51), "aim_r": v(0, 0.02, 1), "hand_l": v(-0.26, -0.18, -0.30), "elbow_l": v(-0.9, 0.2, 0), "aim_l": v(-0.3, -0.2, -1), "face_l": v(0, -1, 0),
		"expression": &"shout",
	})
	# Roll-back: the catch is drawn in past the hip with both hands.
	var haul: RigPose = p(r, {
		"hip": v(0.05, 0.570, -0.03), "hip_rot": v(-4, -40, 0), "trunk": v(0, -16, 4), "look": v(4, 0, 0),
		"foot_l": v(-0.17, 0, 0.62), "step_l": v(-8, 4, 0), "foot_r": v(0.21, 0, -0.46), "step_r": v(0, -46, 0),
		"hand_r": v(0.12, -0.18, 0.14), "elbow_r": v(1, 0, -0.4), "aim_r": v(-0.2, 0.3, 1), "face_r": v(-0.3, 1, 0.2),
		"hand_l": v(0.12, -0.12, 0.32), "aim_l": v(0.3, 0.2, 1), "face_l": v(0.3, -1, 0), "grip_r": &"loose", "expression": &"fierce",
	})
	c[&"water_running_line:3"] = RigClip.move(&"water_running_line:3").key(0, coil).key(0.55, over).key(1, snap, HIT) \
		.key(1.5, p(snap, {"hip": v(-0.03, 0.572, 0.24), "hand_r": v(-0.03, 0.02, 0.49)})).key(2.35, haul).home(r, 0.5)


## Heavy, Sluice Gate. The arms open and gather a circle as wide as they
## reach while the weight sinks onto the back leg, hold it against the chest,
## and the back leg lets it all go at once through two palms.
static func _heavy(c: Dictionary[StringName, RigClip], r: RigPose) -> void:
	var part: RigPose = p(r, {
		"hip": v(0.02, 0.625, 0.08), "hip_rot": v(2, -20, 0), "trunk": v(4, 6, 0),
		"hand_l": v(-0.24, -0.26, 0.28), "hand_r": v(0.26, -0.28, 0.24), "elbow_l": v(-1, -0.2, -0.2), "elbow_r": v(1, -0.2, -0.2),
		"aim_l": v(-0.4, -0.6, 0.8), "aim_r": v(0.4, -0.6, 0.8), "face_l": v(0.3, 0.8, 0.5), "face_r": v(-0.3, 0.8, 0.5), "grip_l": &"palm", "grip_r": &"palm",
	})
	var wide: RigPose = p(part, {
		"hip": v(0.04, 0.635, 0.02), "hip_rot": v(-6, -30, 0), "trunk": v(-10, 8, 0), "look": v(4, 0, 0),
		"hand_l": v(-0.40, 0.16, 0.16), "hand_r": v(0.42, 0.14, 0.08), "elbow_l": v(-0.6, -1, -0.2), "elbow_r": v(0.6, -1, -0.2),
		"aim_l": v(-0.8, 0.8, 0.2), "aim_r": v(0.8, 0.8, 0.2), "face_l": v(0.7, 0.1, 0.7), "face_r": v(-0.7, 0.1, 0.7), "expression": &"fierce",
	})
	var gather: RigPose = p(part, {
		"hip": v(0.05, 0.605, -0.03), "hip_rot": v(-2, -26, 0), "trunk": v(8, 14, 0), "look": v(4, 0, 0),
		"step_l": v(-16, 4, 0),
		"hand_l": v(0.03, -0.10, 0.18), "hand_r": v(-0.02, -0.12, 0.16), "elbow_l": v(-1, -0.6, -0.3), "elbow_r": v(1, -0.6, -0.3),
		"aim_l": v(0.1, 1, 0.1), "aim_r": v(-0.1, 1, 0.1), "face_l": v(0.2, 0, 1), "face_r": v(-0.2, 0, 1), "expression": &"grit",
	})
	var sink: RigPose = p(gather, {"hip": v(0.05, 0.590, -0.05), "trunk": v(14, 14, 0), "hand_l": v(0.04, -0.20, 0.12), "hand_r": v(-0.03, -0.22, 0.10)})
	var release: RigPose = p(gather, {
		"hip": v(-0.02, 0.565, 0.23), "hip_rot": v(14, -4, 0), "trunk": v(12, 4, 0), "look": v(-2, 0, 0),
		"foot_l": v(-0.18, 0, 0.62), "step_l": v(0, 4, 0), "foot_r": v(0.21, 0, -0.46), "step_r": v(18, -30, 0), "knee_r": v(0.4, 0, 1),
		"hand_l": v(0.07, 0.04, 0.50), "hand_r": v(-0.07, 0.04, 0.50), "aim_l": v(0.1, 1, 0.3), "aim_r": v(-0.1, 1, 0.3), "face_l": v(0, -0.1, 1), "face_r": v(0, -0.1, 1),
		"elbow_l": v(-1, -0.6, 0), "elbow_r": v(1, -0.6, 0), "grip_l": &"spread", "grip_r": &"spread", "expression": &"shout",
	})
	var ebb: RigPose = p(release, {
		"hip": v(-0.01, 0.582, 0.19), "hip_rot": v(7, -10, 0), "trunk": v(6, 4, 0),
		"hand_l": v(-0.05, -0.10, 0.45), "hand_r": v(0.05, -0.12, 0.43), "aim_l": v(0, 0.2, 1), "aim_r": v(0, 0.2, 1), "face_l": v(0, -1, 0.2), "face_r": v(0, -1, 0.2),
		"grip_l": &"palm", "grip_r": &"palm", "expression": &"fierce",
	})
	c[&"water_sluice_gate"] = RigClip.move(&"water_sluice_gate").key(0, part).key(0.36, wide).key(0.68, gather).key(0.84, sink) \
		.key(1, release, HIT).key(1.6, p(release, {"hip": v(-0.02, 0.568, 0.30)})).key(2.25, ebb).home(r, 0.6)


## Special, Skipping Stones. Cloud hands: one hand passes the face as the
## other passes the waist, and each flicks a disc as it comes by. Right,
## left, right, the waist turning under all three without a stop. The discs
## leave when the move's own file says they do.
static func _special(c: Dictionary[StringName, RigClip], r: RigPose) -> void:
	var span: float = 19.0
	var interval: float = 8.0
	var def: ElementDef = ElementRegistry.get_element(&"water")
	var data: MoveData = def.moves.get(Sim.SLOT_RANGED) if def != null else null
	if data != null:
		interval = float(data.params.get("interval", 6))
		span = (float(data.params.get("count", 3)) - 1.0) * interval + data.active
	var lift: RigPose = p(r, {
		"hip": v(0.06, 0.610, -0.03), "hip_rot": v(0, -48, 0), "trunk": v(4, -18, 2),
		"hand_r": v(0.20, -0.20, -0.08), "elbow_r": v(1, -0.2, -0.4), "aim_r": v(0.5, -0.2, 0.3), "face_r": v(-0.4, 1, 0),
		"hand_l": v(0.14, 0.04, 0.38), "aim_l": v(0.7, 0.7, 0.2), "face_l": v(0.2, 0, -1), "grip_r": &"palm",
	})
	var cloud: RigPose = p(lift, {
		"hip": v(0.04, 0.605, 0.03), "hip_rot": v(2, -30, 0), "trunk": v(5, -12, 0),
		"hand_r": v(0.26, 0.18, 0.12), "elbow_r": v(0.9, -0.7, 0), "aim_r": v(-0.2, 1, 0), "face_r": v(-0.3, 0, -1),
		"hand_l": v(0.04, -0.16, 0.34), "aim_l": v(0.7, -0.2, 0.7), "face_l": v(0, -1, 0), "expression": &"fierce",
	})
	var flick_r: RigPose = p(r, {
		"hip": v(-0.03, 0.600, 0.12), "hip_rot": v(6, 10, 0), "trunk": v(7, 24, -3),
		"foot_l": v(-0.16, 0, 0.48), "step_l": v(0, 6, 0), "step_r": v(20, -40, 0),
		"hand_r": v(0.0, 0.08, 0.49), "elbow_r": v(0.9, -0.6, 0), "aim_r": v(-0.1, 0.1, 1), "face_r": v(-0.2, -1, 0.1),
		"hand_l": v(-0.20, -0.26, 0.10), "elbow_l": v(-1, -0.1, -0.4), "aim_l": v(-0.2, -0.2, 0.8), "face_l": v(0.4, 1, 0),
		"grip_l": &"palm", "grip_r": &"palm", "expression": &"fierce",
	})
	var turn_l: RigPose = p(flick_r, {
		"hip": v(-0.02, 0.593, 0.12), "hip_rot": v(4, -4, 0), "trunk": v(6, 8, 0),
		"hand_r": v(-0.02, -0.14, 0.38), "aim_r": v(-0.5, -0.4, 0.8), "hand_l": v(-0.30, 0.10, 0.20), "aim_l": v(0.1, 1, 0.2), "face_l": v(0.3, 0, -1),
	})
	var flick_l: RigPose = p(flick_r, {
		"hip": v(0.04, 0.600, 0.11), "hip_rot": v(4, -42, 0), "trunk": v(6, -20, 3), "step_r": v(8, -48, 0),
		"hand_l": v(0.0, 0.08, 0.49), "elbow_l": v(-0.9, -0.6, 0), "aim_l": v(0.1, 0.1, 1), "face_l": v(0.2, -1, 0.1),
		"hand_r": v(0.20, -0.26, 0.08), "elbow_r": v(1, -0.1, -0.4), "aim_r": v(0.2, -0.2, 0.8), "face_r": v(-0.4, 1, 0),
	})
	var turn_r: RigPose = p(flick_l, {
		"hip": v(0.02, 0.587, 0.13), "hip_rot": v(6, -22, 0), "trunk": v(7, -6, 0),
		"hand_l": v(0.02, -0.14, 0.38), "aim_l": v(0.5, -0.4, 0.8), "hand_r": v(0.30, 0.14, 0.18), "aim_r": v(-0.1, 1, 0.2), "face_r": v(-0.3, 0, -1),
	})
	var last: RigPose = p(flick_r, {
		"hip": v(-0.04, 0.585, 0.20), "hip_rot": v(12, 24, 0), "trunk": v(12, 26, -4), "step_r": v(30, -30, 0),
		"hand_r": v(-0.02, 0.08, 0.50), "hand_l": v(-0.30, -0.10, -0.22), "elbow_l": v(-0.9, -0.2, 0), "aim_l": v(-0.4, -0.1, -0.9), "face_l": v(0, -1, 0), "expression": &"shout",
	})
	var drift: RigPose = p(last, {
		"hip": v(-0.03, 0.595, 0.14), "hip_rot": v(6, 16, 0), "trunk": v(8, 20, -2),
		"hand_r": v(-0.14, -0.06, 0.43), "aim_r": v(-0.6, -0.1, 0.8), "hand_l": v(-0.32, -0.16, -0.06), "expression": &"calm",
	})
	var gap: float = interval / span
	c[&"water_skipping_stones"] = RigClip.move(&"water_skipping_stones").key(0, lift).key(0.55, cloud) \
		.key(1, flick_r, HIT).key(1.0 + gap * 0.5, turn_l).key(1.0 + gap, flick_l, HIT).key(1.0 + gap * 1.5, turn_r).key(1.0 + gap * 2.0, last, HIT) \
		.key(2.3, drift).home(r, 0.6)


## Signature, High Water. One slow spiral, from the floor to as high as the
## hands will go, the body winding up out of its own legs. The breath is
## held. Then the drop, the only time a Tidewright is planted.
static func _signature(c: Dictionary[StringName, RigClip], r: RigPose) -> void:
	var low: RigPose = p(r, {
		"hip": v(0.08, 0.54, 0.02), "hip_rot": v(14, -44, 0), "trunk": v(22, -22, 4), "look": v(8, 0, 0),
		"foot_l": v(-0.16, 0, 0.48), "step_l": v(0, 10, 0), "foot_r": v(0.21, 0, -0.46), "step_r": v(0, -52, 0),
		"hand_r": v(0.20, -0.44, 0.06), "hand_l": v(0.24, -0.38, 0.20), "elbow_l": v(-0.8, 0.2, 0.4), "elbow_r": v(1, 0.2, -0.3),
		"aim_l": v(0.6, -0.8, 0.2), "aim_r": v(0.5, -1, 0), "face_l": v(0.2, 0.3, -1), "face_r": v(-0.4, 0.4, 0.8), "grip_l": &"palm", "grip_r": &"palm",
	})
	var sweep: RigPose = p(low, {
		"hip": v(-0.03, 0.55, 0.08), "hip_rot": v(12, 6, 0), "trunk": v(18, 14, -2), "look": v(6, 0, 0),
		"hand_r": v(-0.10, -0.32, 0.36), "hand_l": v(-0.16, -0.34, 0.30), "aim_l": v(-0.3, -0.4, 1), "aim_r": v(-0.4, -0.3, 1), "face_l": v(0.4, 1, 0), "face_r": v(-0.4, 1, 0),
		"elbow_l": v(-1, -0.1, -0.2), "elbow_r": v(1, -0.2, 0),
	})
	var left: RigPose = p(sweep, {
		"hip": v(-0.05, 0.58, 0.0), "hip_rot": v(4, 30, 0), "trunk": v(4, 28, -4), "look": v(0, 8, 0), "step_r": v(18, -30, 0),
		"hand_l": v(-0.40, 0.02, 0.10), "hand_r": v(-0.28, -0.02, 0.30), "aim_l": v(-1, 0.3, 0.2), "aim_r": v(-0.9, 0.3, 0.4), "face_l": v(0.2, 1, 0.2), "face_r": v(0, 0.5, -1),
		"expression": &"fierce",
	})
	var behind: RigPose = p(left, {
		"foot_l": v(-0.15, 0, 0.16), "step_l": v(6, 8, 0), "hip": v(0.0, 0.76, -0.12), "hip_rot": v(-4, 2, 0), "trunk": v(-8, 4, 0), "look": v(-6, 0, 0), "step_r": v(10, -44, 0),
		"hand_l": v(-0.20, 0.38, 0.12), "hand_r": v(0.02, 0.32, 0.30), "aim_l": v(-0.1, 1, 0.1), "aim_r": v(-0.3, 1, 0.2), "face_l": v(0.6, 0, 0.6), "face_r": v(-0.4, 0, -0.8),
		"elbow_l": v(-1, -0.2, 0.2), "elbow_r": v(1, -0.2, 0.3),
	})
	var crest: RigPose = p(behind, {
		"hip": v(0.02, 0.86, -0.14), "hip_rot": v(-8, -22, 0), "trunk": v(-16, -8, 0), "look": v(-14, 0, 0),
		"foot_r": v(0.21, 0, -0.46), "step_l": v(24, 8, 0), "step_r": v(26, -34, 0),
		"hand_l": v(0.05, 0.49, 0.02), "hand_r": v(-0.03, 0.49, -0.02), "aim_l": v(0.2, 1, -0.2), "aim_r": v(-0.2, 1, -0.2), "face_l": v(0, 0.2, 1), "face_r": v(0, 0.2, 1),
	})
	var breath: RigPose = p(crest, {"hip": v(0.02, 0.875, -0.16), "trunk": v(-20, -8, 0)})
	var drop: RigPose = p(r, {
		"hip": v(0.0, 0.50, 0.26), "hip_rot": v(22, -8, 0), "trunk": v(28, 0, 0), "look": v(2, 0, 0),
		"foot_l": v(-0.18, 0, 0.60), "step_l": v(0, 6, 0), "foot_r": v(0.21, 0, -0.46), "step_r": v(32, -30, 0), "knee_r": v(0.6, -0.3, 1),
		"hand_l": v(-0.02, -0.34, 0.36), "hand_r": v(0.02, -0.34, 0.36), "elbow_l": v(-1, -0.1, 0), "elbow_r": v(1, -0.1, 0),
		"aim_l": v(0.1, 0.1, 1), "aim_r": v(-0.1, 0.1, 1), "face_l": v(0, -1, 0.2), "face_r": v(0, -1, 0.2), "grip_l": &"spread", "grip_r": &"spread", "expression": &"shout",
	})
	# The wave runs for half a second after the hands have thrown it down, and
	# the body runs with it: over the front knee behind the crest, then up as
	# it spreads, with the palms parting the water to either side.
	var follow: RigPose = p(drop, {
		"hip": v(-0.03, 0.51, 0.28), "hip_rot": v(20, 10, 0), "trunk": v(20, 6, 0), "look": v(-4, 0, 0), "step_r": v(40, -26, 0),
		"hand_l": v(-0.08, -0.20, 0.44), "hand_r": v(0.08, -0.20, 0.44), "aim_l": v(0.1, 0.7, 1), "aim_r": v(-0.1, 0.7, 1), "face_l": v(-0.2, -0.3, 1), "face_r": v(0.2, -0.3, 1),
	})
	var part: RigPose = p(follow, {
		"hip": v(0.01, 0.55, 0.23), "hip_rot": v(13, -4, 0), "trunk": v(12, 2, 0), "look": v(-2, 0, 0), "step_r": v(28, -34, 0),
		"hand_l": v(-0.30, -0.10, 0.36), "hand_r": v(0.30, -0.10, 0.36), "aim_l": v(-0.3, 1, 0.5), "aim_r": v(0.3, 1, 0.5), "face_l": v(-0.8, 0, 0.6), "face_r": v(0.8, 0, 0.6), "expression": &"grit",
	})
	var wide: RigPose = p(part, {
		"hip": v(0.03, 0.585, 0.15), "hip_rot": v(8, -16, 0), "trunk": v(6, 0, 0), "step_r": v(16, -42, 0),
		"hand_l": v(-0.43, -0.08, 0.16), "hand_r": v(0.43, -0.12, 0.14), "aim_l": v(-0.8, 0.5, 0.3), "aim_r": v(0.8, 0.5, 0.3),
	})
	var ebb: RigPose = p(drop, {
		"hip": v(0.01, 0.59, 0.07), "hip_rot": v(6, -20, 0), "trunk": v(10, 4, 0), "step_r": v(10, -44, 0),
		"hand_l": v(-0.16, -0.18, 0.36), "hand_r": v(0.22, -0.26, 0.22), "grip_l": &"palm", "grip_r": &"palm", "expression": &"fierce",
	})
	c[&"water_high_water"] = RigClip.move(&"water_high_water").key(0, low).key(0.24, sweep).key(0.44, left).key(0.62, behind).key(0.78, crest).key(0.88, breath) \
		.key(1, drop, HIT).key(1.12, p(drop, {"hip": v(0.0, 0.495, 0.265)})).key(1.5, follow, FLOW).key(1.85, part, FLOW).key(2.15, wide, FLOW).key(2.55, ebb, FLOW).home(r, 0.6)


## Being hit, water gives. The struck shoulder rolls back and comes round; a
## heavy blow is walked off in three steps with the arms still circling.
static func _struck(c: Dictionary[StringName, RigClip], r: RigPose) -> void:
	var roll: RigPose = p(r, {
		"hip": v(0.06, 0.585, -0.22), "hip_rot": v(-12, 8, 0), "trunk": v(-20, 42, -10), "look": v(-12, 24, -8),
		"hand_l": v(-0.38, 0.06, 0.04), "elbow_l": v(-1, -0.3, -0.2), "aim_l": v(-0.8, 0.6, 0.2), "hand_r": v(0.14, -0.20, 0.26), "aim_r": v(0, 0.3, 1),
		"step_l": v(-10, 4, 0), "grip_l": &"loose", "grip_r": &"loose", "expression": &"pain",
	})
	var under: RigPose = p(roll, {
		"hip": v(0.04, 0.575, -0.16), "hip_rot": v(-2, -22, 0), "trunk": v(2, 18, -2), "look": v(2, 6, 0),
		"hand_l": v(-0.24, -0.22, 0.24), "hand_r": v(0.10, -0.28, 0.18), "expression": &"grit",
	})
	c[&"hit"] = RigClip.timed(&"hit", 30.0).key(0, roll).key(11, under, FLOW).key(30, r, FLOW)

	var fold: RigPose = p(r, {
		"hip": v(0.02, 0.545, -0.20), "hip_rot": v(18, -16, 0), "trunk": v(32, -6, 0), "look": v(26, 0, 0),
		"hand_l": v(-0.04, -0.12, 0.42), "hand_r": v(0.06, -0.18, 0.40), "elbow_l": v(-1, -0.3, 0), "elbow_r": v(1, -0.3, 0), "aim_l": v(0, -0.4, 1), "aim_r": v(0, -0.4, 1),
		"foot_l": v(-0.16, 0, 0.42), "step_l": v(-10, 4, 0), "foot_r": v(0.21, 0, -0.46),
		"grip_l": &"loose", "grip_r": &"loose", "expression": &"pain",
	})
	var reel: RigPose = p(fold, {
		"hip": v(-0.04, 0.565, -0.26), "hip_rot": v(-8, 26, -4), "trunk": v(-12, 22, -8), "look": v(-10, 10, -6),
		"foot_l": v(-0.20, 0, -0.44), "step_l": v(8, 30, 0), "foot_r": v(0.18, 0, -0.10), "step_r": v(0, -30, 0),
		"hand_l": v(-0.38, 0.08, 0.02), "hand_r": v(0.30, 0.16, 0.24), "aim_l": v(-1, 0.3, 0), "aim_r": v(0.5, 0.8, 0.4),
	})
	var catch_: RigPose = p(fold, {
		"hip": v(0.04, 0.545, -0.20), "hip_rot": v(4, -22, 2), "trunk": v(8, -6, 4), "look": v(4, 4, 0),
		"foot_l": v(-0.16, 0, 0.44), "step_l": v(0, 4, 0), "foot_r": v(0.21, 0, -0.46), "step_r": v(0, -52, 0),
		"hand_l": v(-0.20, -0.24, 0.30), "hand_r": v(0.34, -0.10, 0.06), "aim_r": v(0.8, -0.2, 0.4), "expression": &"grit",
	})
	c[&"hit_heavy"] = RigClip.timed(&"hit_heavy", 44.0).key(0, fold).key(14, reel, FLOW).key(28, catch_, FLOW).key(44, r, FLOW)

	# Down light: one long sinking turn into the back leg, a palm skimming the
	# floor, and up out of it.
	var skim: RigPose = p(r, {
		"hip": v(0.08, 0.440, -0.12), "hip_rot": v(16, -40, 0), "trunk": v(24, 6, 0), "look": v(-2, 0, 0),
		"foot_l": v(-0.22, 0, 0.48), "step_l": v(-6, 4, 0), "foot_r": v(0.26, 0, -0.26), "step_r": v(16, -54, 0),
		"hand_l": v(-0.10, -0.42, 0.24), "elbow_l": v(-1, 0.1, 0), "aim_l": v(-0.2, -0.3, 1), "face_l": v(0, -1, 0.1),
		"hand_r": v(0.34, 0.06, -0.26), "elbow_r": v(1, -0.2, 0), "aim_r": v(0.7, 0.3, -0.7), "face_r": v(0, -1, 0), "grip_r": &"palm", "expression": &"grit",
	})
	c[&"land"] = RigClip.timed(&"land", 20.0).key(0, skim, HIT).key(8, p(skim, {"hip": v(0.06, 0.470, -0.10), "hand_l": v(-0.20, -0.36, 0.28), "hand_r": v(0.34, -0.06, -0.20)}), FLOW).key(20, r, FLOW).within(5.0)
