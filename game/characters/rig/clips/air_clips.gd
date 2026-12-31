class_name AirClips
extends ClipSet
## The Galewright. Body mechanics from Baguazhang: the circle walked with the
## feet nearly in one line, the waist wound toward its centre, open palms that
## thread past each other, and power that comes out of unwinding. Light and
## quick, and always turning: where the Tidewright pours, this one whirls. The
## choreography is this game's own.
##
## A spin is written with the hips (see spun): the body goes round, and the
## feet stay where each pose puts them on the floor.


static func ready() -> RigPose:
	# Side-on, feet in one line, lead palm standing at eye height, the other
	# hand closed at the waist.
	return p(null, {
		"hip": v(0.0, 0.75, -0.05), "hip_rot": v(2, -60, 0), "trunk": v(3, 22, -3), "look": v(1, 0, 0),
		"foot_l": v(-0.07, 0, 0.42), "step_l": v(0, 2, 0), "foot_r": v(0.11, 0, -0.38), "step_r": v(0, -66, 0),
		"hand_l": v(0.02, 0.11, 0.47), "elbow_l": v(-0.5, -1, 0), "aim_l": v(0.05, 1, 0.2), "face_l": v(0.1, 0, 1),
		"hand_r": v(0.13, -0.29, 0.05), "elbow_r": v(0.7, 0.1, -1), "aim_r": v(0.25, 0.1, 1), "face_r": v(-0.6, 1, 0),
		"grip_l": &"palm", "grip_r": &"fist", "expression": &"fierce",
	})


## Nearly weightless: long low steps set down close to one line.
static func stride() -> RigStride:
	var s := RigStride.new()
	s.speeds = PackedFloat32Array([0.0, 2.0, 6.9, 9.4])
	s.step = PackedFloat32Array([0.38, 0.74, 1.62, 1.78])
	s.down = PackedFloat32Array([0.66, 0.56, 0.36, 0.30])
	s.width = PackedFloat32Array([0.09, 0.07, 0.055, 0.05])
	s.lift = PackedFloat32Array([0.05, 0.07, 0.13, 0.19])
	s.kick = PackedFloat32Array([10.0, 20.0, 50.0, 74.0])
	s.push = PackedFloat32Array([16.0, 30.0, 44.0, 48.0])
	s.toes_out = 3.0
	s.reach = 0.44
	return s


static func build() -> Dictionary[StringName, RigClip]:
	var r: RigPose = ready()
	var c: Dictionary[StringName, RigClip] = reactions(r)
	c[&"idle"] = _idle(r)
	c[&"run"] = _glide(r)
	_guard(c, r)
	_dodge(c, r)
	_light(c, r)
	_heavy(c, r)
	_special(c, r)
	_signature(c, r)
	_hurt(c, r)
	AirScenes.add(c, r)
	return c


# ---- spins ---------------------------------------------------------------------

## A direction or a place on the floor, turned `deg` to the left.
static func swung(a: Vector3, deg: float) -> Vector3:
	var t: float = deg_to_rad(deg)
	return Vector3(a.x * cos(t) - a.z * sin(t), a.y, a.x * sin(t) + a.z * cos(t))


## The pose with everything above the feet turned `deg` to the left. The feet
## belong to the floor and are given for each key. `eyes` is where the head
## has got to: a spinning body leaves it behind and then lets it catch up.
static func spun(pose: RigPose, deg: float, changes: Dictionary = {}, eyes: float = INF) -> RigPose:
	var out: RigPose = pose.copy()
	for f: StringName in [&"hand_l", &"hand_r", &"elbow_l", &"elbow_r", &"aim_l", &"aim_r", &"face_l", &"face_r"]:
		out.set(f, swung(pose.get(f), deg))
	out.hip_rot.y += deg
	out.look.y += deg if is_inf(eyes) else eyes
	return p(out, changes)


## The same pose `turns` whole turns further round, feet and all.
static func wound(pose: RigPose, turns: float = 1.0) -> RigPose:
	var by := Vector3(0, 360.0 * turns, 0)
	return p(pose, {"hip_rot": pose.hip_rot + by, "look": pose.look + by, "step_l": pose.step_l + by, "step_r": pose.step_r + by})


# ---- standing, running -----------------------------------------------------------

## Never square and never still: the weight goes from foot to foot, each foot
## in turn toes in or out, and the lead palm draws a slow circle.
static func _idle(r: RigPose) -> RigClip:
	var back: RigPose = p(r, {
		"hip": v(0.03, 0.725, -0.13), "hip_rot": v(0, -68, 2), "trunk": v(4, 30, -5), "look": v(1, 2, 2),
		"foot_l": v(-0.05, 0, 0.36), "step_l": v(0, -14, 0),
		"hand_l": v(0.07, 0.07, 0.44), "aim_l": v(0.25, 1, 0.2), "hand_r": v(0.11, -0.28, 0.08),
	})
	var forward: RigPose = p(r, {
		"hip": v(-0.04, 0.74, 0.05), "hip_rot": v(4, -48, -2), "trunk": v(3, 12, 2), "look": v(1, -2, -2),
		"foot_l": v(-0.12, 0, 0.42), "step_l": v(0, 17, 0), "foot_r": v(0.13, 0, -0.34), "step_r": v(0, -48, 0),
		"hand_l": v(-0.05, 0.13, 0.46), "aim_l": v(-0.15, 1, 0.25), "hand_r": v(0.15, -0.30, 0.01),
	})
	return RigClip.timed(&"idle", 80.0, true).key(0, r).key(20, back).key(40, p(r, {"hip": v(0.0, 0.765, -0.03), "hand_l": v(-0.01, 0.15, 0.465)})).key(60, forward)


## The run: up on the balls of the feet, the head level, the chest wound over
## the hips and both arms streaming behind in one line, like ribbons.
static func _glide(r: RigPose) -> RigClip:
	var trail: RigPose = p(null, {
		"hip": v(0, 0.80, 0), "hip_rot": v(11, 0, 0), "trunk": v(15, 0, 0), "look": v(3, 0, 0),
		"foot_l": v(-0.06, 0, 0), "foot_r": v(0.06, 0, 0),
		"hand_l": v(-0.20, -0.22, -0.34), "elbow_l": v(-1, 0.3, -0.2), "aim_l": v(-0.4, -0.3, -1), "face_l": v(0, -0.5, -0.6),
		"hand_r": v(0.26, -0.05, -0.36), "elbow_r": v(1, 0.2, -0.2), "aim_r": v(0.5, 0.1, -1), "face_r": v(0, -1, 0),
		"grip_l": &"palm", "grip_r": &"palm", "expression": r.expression,
	})
	var c: RigClip = RigClip.timed(&"run", 40.0, true)
	for i: int in 8:
		var t: float = TAU * i / 8.0
		var s: float = sin(t)
		var k: float = cos(t)
		# Right foot forward at 0: the hips go with it and the chest answers.
		c.key(i * 5.0, p(trail, {
			"hip": v(0.012 * s, 0.80 + 0.014 * cos(2.0 * t + 2.4), 0), "hip_rot": v(11, 13.0 * k, 2.0 * s), "trunk": v(15, -26.0 * k - 6.0, -3.0 * s),
			"hand_l": trail.hand_l + v(-0.03 * s, 0.05 * s, 0.09 * k), "hand_r": trail.hand_r + v(0.03 * s, 0.05 * k, -0.07 * k),
		}))
	return c.event(5.0, &"step", {"bone": &"foot_r"}).event(25.0, &"step", {"bone": &"foot_l"})


## Guard, Weathervane: a small step round, and the lead forearm wipes across
## and lets the blow past, the other palm waiting at its elbow.
static func _guard(c: Dictionary[StringName, RigClip], r: RigPose) -> void:
	var open: RigPose = p(r, {
		"hip": v(-0.04, 0.72, -0.08), "hip_rot": v(0, -30, 0), "trunk": v(0, 26, 4), "foot_r": v(0.14, 0.07, -0.37), "step_r": v(14, -46, 0),
		"hand_l": v(-0.24, 0.10, 0.32), "aim_l": v(-0.6, 1, 0.2), "elbow_l": v(-1, -0.6, 0),
		"hand_r": v(0.0, -0.16, 0.26), "aim_r": v(-0.4, 0.6, 1), "face_r": v(-0.6, 0, 1), "elbow_r": v(1, -0.7, -0.2), "grip_r": &"palm", "expression": &"grit",
	})
	# Sat right back out of reach, one arm across and one overhead: a vane.
	var vane: RigPose = p(r, {
		"hip": v(0.04, 0.62, -0.24), "hip_rot": v(2, -84, 0), "trunk": v(4, 10, -10), "look": v(4, 0, 0),
		"foot_l": r.foot_l, "step_l": v(0, -8, 0), "foot_r": v(0.04, 0, -0.32), "step_r": v(0, -78, 0),
		"hand_l": v(0.17, 0.02, 0.37), "aim_l": v(0.15, 1, 0.15), "face_l": v(0.7, 0, 0.7), "elbow_l": v(-0.5, -1, 0.3),
		"hand_r": v(0.02, 0.38, 0.24), "aim_r": v(-0.2, 0.7, 0.9), "face_r": v(-0.1, -0.5, 1), "elbow_r": v(1, 0.2, -0.5),
		"grip_r": &"palm", "expression": &"grit",
	})
	c[&"guard"] = RigClip.timed(&"guard", 18.0).key(0, open).key(5, vane, HIT).key(18, p(vane, {"hip": v(0.03, 0.64, -0.21), "hip_rot": v(2, -76, 0), "hand_l": v(0.13, 0.05, 0.39), "hand_r": v(0.05, 0.40, 0.20)}))


## The dodge. The rules send it any way the player likes, so the body turns
## once right round, low, wrapped up small and then opening: it reads the same
## whichever way it goes. Updraft is the one that leaves the floor.
static func _dodge(c: Dictionary[StringName, RigClip], r: RigPose) -> void:
	var wrapped: RigPose = p(r, {
		"hip": v(0, 0.56, 0), "hip_rot": v(12, 0, 0), "trunk": v(20, 24, 0), "look": v(4, 0, 0),
		"hand_l": v(0.24, -0.14, 0.22), "elbow_l": v(-0.7, -0.6, 0.6), "aim_l": v(1, 0.1, 0.1), "face_l": v(0, -0.4, -1),
		"hand_r": v(-0.20, -0.30, 0.20), "elbow_r": v(0.8, -0.3, 0.5), "aim_r": v(-1, -0.1, 0.1), "face_r": v(0, 0.4, -1),
		"grip_r": &"palm", "expression": &"grit",
	})
	var wings: RigPose = p(wrapped, {
		"hip": v(0, 0.60, 0), "trunk": v(14, 10, 8),
		"hand_l": v(-0.44, 0.14, 0.06), "elbow_l": v(-0.4, -0.8, -0.6), "aim_l": v(-1, 0.4, 0), "face_l": v(0, -1, 0.2),
		"hand_r": v(0.42, -0.18, -0.10), "elbow_r": v(0.4, 0.5, -1), "aim_r": v(1, -0.3, -0.2), "face_r": v(0, -1, 0),
	})
	var slip: RigClip = RigClip.timed(&"dash", 24.0) \
		.key(0, spun(wrapped, -70, {"foot_l": r.foot_l + v(0, 0.05, 0), "step_l": v(0, -20, 0), "foot_r": r.foot_r + v(0, 0.04, 0), "step_r": v(20, -66, 0)}, 0)) \
		.key(5, spun(wrapped, 40, {"foot_l": r.foot_l, "step_l": v(20, 60, 0), "foot_r": v(0.30, 0.10, 0.06), "step_r": v(20, 10, 0)}, 0)) \
		.key(9, spun(wrapped, 140, {"foot_l": v(-0.06, 0.05, 0.22), "step_l": v(26, 150, 0), "foot_r": v(-0.14, 0.08, 0.34), "step_r": v(10, 110, 0)}, 60)) \
		.key(13, spun(wings, 230, {"foot_l": v(0.14, 0.08, 0.02), "step_l": v(24, 240, 0), "foot_r": v(-0.10, 0, -0.10), "step_r": v(16, 200, 0)}, 320)) \
		.key(18, spun(wings, 300, {"hip": v(0, 0.62, 0), "foot_l": v(-0.06, 0, 0.44), "step_l": v(0, 350, 0), "foot_r": v(0.10, 0, -0.34), "step_r": v(18, 290, 0)}, 360)) \
		.key(24, wound(p(r, {"hip": v(0, 0.70, 0)}))) \
		.event(1, &"dust", {"bone": &"foot_r", "size": 0.6})
	c[&"dash"] = slip
	c[&"air_circle_slip"] = slip

	var press: RigPose = p(r, {
		"hip": v(0, 0.46, -0.02), "hip_rot": v(16, -30, 0), "trunk": v(28, 6, 0), "look": v(-4, 0, 0),
		"foot_l": v(-0.14, 0, 0.20), "step_l": v(12, 14, 0), "foot_r": v(0.16, 0, -0.18), "step_r": v(16, -30, 0),
		"hand_l": v(-0.18, -0.36, 0.18), "aim_l": v(-0.2, 0.1, 1), "face_l": v(0, -1, 0), "elbow_l": v(-1, 0.4, -0.2),
		"hand_r": v(0.18, -0.36, 0.12), "aim_r": v(0.2, 0.1, 1), "face_r": v(0, -1, 0), "elbow_r": v(1, 0.4, -0.2),
		"grip_l": &"spread", "grip_r": &"spread", "expression": &"grit",
	})
	var rise: RigPose = p(press, {
		"hip": v(0, 0.92, 0), "hip_rot": v(-4, 0, 0), "trunk": v(-6, 10, 0), "look": v(4, 0, 0),
		"foot_l": v(-0.08, 0.12, 0.02), "step_l": v(58, 0, 0), "foot_r": v(0.06, 0.34, -0.06), "step_r": v(50, 0, 0), "knee_r": v(0.3, 0.4, 1),
		"hand_l": v(-0.26, -0.40, -0.02), "hand_r": v(0.26, -0.40, -0.02), "aim_l": v(-0.8, 0.1, 0.5), "aim_r": v(0.8, 0.1, 0.5), "expression": &"fierce",
	})
	var float_: RigPose = p(rise, {
		"hip_rot": v(8, 0, 0), "trunk": v(8, 14, 0), "look": v(10, 0, 0),
		"foot_l": v(-0.10, 0.26, -0.24), "foot_r": v(0.08, 0.40, 0.14), "step_r": v(30, 0, 0),
		"hand_l": v(-0.44, 0.14, 0.04), "hand_r": v(0.44, 0.10, 0.0), "aim_l": v(-1, 0.3, 0), "aim_r": v(1, 0.3, 0), "face_l": v(0, -1, 0), "face_r": v(0, -1, 0),
		"elbow_l": v(-0.5, -1, -0.3), "elbow_r": v(0.5, -1, -0.3),
	})
	c[&"air_updraft"] = RigClip.move(&"air_updraft").key(0, press) \
		.key(1, _aloft(spun(rise, 30, {}, 0), 30)).key(1.33, _aloft(spun(rise, 130, {}, 60), 130)).key(1.66, _aloft(spun(float_, 230, {}, 320), 230)) \
		.key(2, _aloft(spun(float_, 300, {}, 360), 300)).key(3, wound(p(r, {"hip": v(0, 0.70, 0), "foot_l": v(-0.09, 0.04, 0.30), "foot_r": v(0.11, 0.04, -0.28)}))) \
		.event(0.6, &"dust", {"ahead": 0.0, "size": 1.4})


## Off the floor the feet go round with the body.
static func _aloft(pose: RigPose, deg: float) -> RigPose:
	return p(pose, {"foot_l": swung(pose.foot_l, deg), "foot_r": swung(pose.foot_r, deg),
		"step_l": pose.step_l + v(0, deg, 0), "step_r": pose.step_r + v(0, deg, 0)})


# ---- attacks -----------------------------------------------------------------------

## Light, Threading Palms. One palm goes out along the other arm as that one
## comes home under it, three times, and the feet walk the circle: the lead
## palm, the rear palm with the whole body turned through behind it, then a
## long low step and both arms thrown open in one line.
static func _light(c: Dictionary[StringName, RigClip], r: RigPose) -> void:
	var load_1: RigPose = p(r, {
		"hip": v(0.03, 0.70, -0.12), "hip_rot": v(2, -84, 0), "trunk": v(6, -16, -6), "look": v(2, 4, 0),
		"foot_l": v(-0.05, 0.05, 0.28), "step_l": v(-8, -20, 0),
		"hand_l": v(0.20, -0.16, 0.16), "elbow_l": v(-0.8, -0.8, 0.1), "aim_l": v(0.5, 0.4, 1), "face_l": v(0, 1, 0),
		"hand_r": v(-0.10, -0.02, 0.32), "elbow_r": v(0.9, -0.6, 0), "aim_r": v(-0.2, 1, 0.5), "face_r": v(-0.2, 0, 1), "grip_r": &"palm", "expression": &"grit",
	})
	var palm_1: RigPose = p(r, {
		"hip": v(-0.03, 0.66, 0.14), "hip_rot": v(6, -74, 0), "trunk": v(7, -8, 8), "look": v(2, 4, 0),
		"foot_l": v(-0.11, 0, 0.60), "step_l": v(0, 14, 0), "foot_r": r.foot_r, "step_r": v(8, -70, 0),
		"hand_l": v(0.03, 0.07, 0.52), "elbow_l": v(-0.6, -1, 0), "aim_l": v(0.05, 0.9, 0.7), "face_l": v(0.1, -0.2, 1),
		"hand_r": v(-0.16, -0.12, 0.20), "elbow_r": v(0.9, -0.5, -0.2), "aim_r": v(-0.6, 0.8, 0.5), "face_r": v(-0.4, 0, 1), "grip_r": &"palm", "expression": &"shout",
	})
	c[&"air_threading_palms"] = RigClip.move(&"air_threading_palms").key(0, load_1).key(1, palm_1, HIT) \
		.key(1.8, p(palm_1, {"hip": v(-0.05, 0.67, 0.18), "hip_rot": v(6, -66, 0), "hand_l": v(-0.05, 0.09, 0.50), "expression": &"fierce"})).home(r, 0.6)

	var load_2: RigPose = p(palm_1, {
		"hip": v(-0.02, 0.70, 0.08), "hip_rot": v(4, -44, 0), "trunk": v(6, -20, 4),
		"foot_r": v(0.14, 0.07, -0.06), "step_r": v(16, -30, 0), "foot_l": v(-0.11, 0, 0.44), "step_l": v(0, 26, 0),
		"hand_l": v(0.12, 0.02, 0.36), "hand_r": v(0.0, -0.16, 0.14), "aim_r": v(-0.2, 0.2, 1), "face_r": v(0, 1, 0), "expression": &"grit",
	})
	var palm_2: RigPose = p(r, {
		"hip": v(0.05, 0.67, 0.18), "hip_rot": v(6, 52, 0), "trunk": v(8, 18, -8), "look": v(2, -4, 0),
		"foot_r": v(0.10, 0, 0.60), "step_r": v(0, 16, 0), "foot_l": v(-0.12, 0, -0.28), "step_l": v(16, 62, 0),
		"hand_r": v(-0.04, 0.09, 0.52), "elbow_r": v(0.6, -1, 0), "aim_r": v(-0.05, 0.9, 0.7), "face_r": v(-0.1, -0.2, 1),
		"hand_l": v(0.18, -0.14, 0.18), "elbow_l": v(-0.9, -0.5, -0.2), "aim_l": v(0.6, 0.8, 0.5), "face_l": v(0.4, 0, 1), "grip_r": &"palm", "expression": &"shout",
	})
	c[&"air_threading_palms:2"] = RigClip.move(&"air_threading_palms:2").key(0, load_2).key(1, palm_2, HIT) \
		.key(1.8, p(palm_2, {"hip": v(0.06, 0.68, 0.22), "hip_rot": v(6, 60, 0), "hand_r": v(0.04, 0.11, 0.50), "expression": &"fierce"})).home(r, 0.5)

	var load_3: RigPose = p(palm_2, {
		"hip": v(0.04, 0.64, 0.10), "hip_rot": v(8, 20, 0), "trunk": v(16, 24, 0),
		"foot_l": v(-0.16, 0.06, 0.16), "step_l": v(10, 20, 0), "foot_r": v(0.12, 0, 0.30), "step_r": v(0, -20, 0),
		"hand_l": v(0.22, -0.26, 0.20), "aim_l": v(0.8, -0.2, 0.6), "face_l": v(0, 1, 0),
		"hand_r": v(-0.16, 0.02, 0.30), "aim_r": v(-0.8, 0.5, 0.4), "face_r": v(0, -1, 0), "expression": &"grit",
	})
	var palm_3: RigPose = p(r, {
		"hip": v(-0.02, 0.54, 0.20), "hip_rot": v(4, -86, 0), "trunk": v(2, -6, 14), "look": v(4, 6, 0),
		"foot_l": v(-0.10, 0, 0.78), "step_l": v(0, 0, 0), "foot_r": v(0.12, 0, -0.40), "step_r": v(8, -84, 0),
		"hand_l": v(0.0, 0.17, 0.49), "elbow_l": v(-0.4, -1, 0), "aim_l": v(0, 0.8, 0.8), "face_l": v(0.05, -0.2, 1),
		"hand_r": v(0.10, -0.16, -0.48), "elbow_r": v(0.5, -0.6, 0.4), "aim_r": v(0.1, -0.1, -1), "face_r": v(0.3, 0.9, 0), "grip_r": &"palm", "expression": &"shout",
	})
	c[&"air_threading_palms:3"] = RigClip.move(&"air_threading_palms:3").key(0, load_3).key(1, palm_3, HIT) \
		.key(1.8, p(palm_3, {"hip": v(-0.03, 0.55, 0.24), "hand_l": v(-0.05, 0.20, 0.475), "expression": &"fierce"})).home(r, 0.55) \
		.event(1, &"dust", {"bone": &"foot_l", "size": 0.5})


## Heavy, Mill Turn. Wind the waist up until the back shows, hang there, and
## let it all go: one whole turn with a palm out at the end of the arm like a
## sail, and a planted foot to stop it.
static func _heavy(c: Dictionary[StringName, RigClip], r: RigPose) -> void:
	# As it is with the hips facing front. Both arms are wrapped the way the
	# spin will not go.
	var coil: RigPose = p(r, {
		"hip": v(0.0, 0.58, -0.02), "hip_rot": v(10, 0, 0), "trunk": v(14, -42, -4), "look": v(4, 0, 0),
		"hand_l": v(0.36, -0.10, 0.14), "elbow_l": v(-0.4, -0.7, 0.8), "aim_l": v(1, 0.2, -0.2), "face_l": v(0, -0.6, -0.8),
		"hand_r": v(0.22, -0.18, -0.38), "elbow_r": v(1, 0, -0.2), "aim_r": v(0.4, 0.1, -1), "face_r": v(0.3, 1, 0), "grip_r": &"palm", "expression": &"grit",
	})
	var sail: RigPose = p(coil, {
		"hip": v(0.0, 0.70, 0.02), "hip_rot": v(2, 0, -4), "trunk": v(4, 26, -8),
		"hand_r": v(0.46, 0.06, 0.20), "elbow_r": v(0.3, -0.9, -0.4), "aim_r": v(1, 0.7, 0.3), "face_r": v(-0.4, 0, 1),
		"hand_l": v(-0.30, 0.26, -0.18), "elbow_l": v(-1, 0.1, 0.2), "aim_l": v(-0.4, 1, -0.2), "face_l": v(-0.6, 0.3, 0.3), "expression": &"shout",
	})
	var plant: RigPose = p(sail, {
		"hip": v(0.0, 0.55, 0.0), "hip_rot": v(6, 0, 0), "trunk": v(8, 20, -4),
		"hand_r": v(0.47, -0.02, 0.14), "hand_l": v(-0.36, 0.10, -0.22), "expression": &"fierce",
	})
	# Both feet begin where the stance has them. The spin turns on the front
	# one and the back one sweeps all the way round to where it was.
	var on: Dictionary = {"foot_l": r.foot_l, "foot_r": r.foot_r}
	c[&"air_mill_turn"] = RigClip.move(&"air_mill_turn") \
		.key(0, spun(p(coil, on), -92, {"hip": v(0.02, 0.68, -0.06), "step_l": v(0, -24, 0), "step_r": v(0, -80, 0)}, 0)) \
		.key(0.5, spun(p(coil, on), -150, {"step_l": v(0, -60, 0), "step_r": v(0, -122, 0)}, -30)) \
		.key(0.74, spun(p(coil, on), -158, {"hip": v(0.0, 0.54, 0.02), "step_l": v(6, -62, 0), "step_r": v(26, -130, 0)}, -36)) \
		.key(0.88, spun(p(coil, on), -96, {"hip": v(0.0, 0.58, 0.10), "trunk": v(12, -30, -4), "step_l": v(12, -30, 0), "foot_r": v(0.22, 0.07, -0.34), "step_r": v(30, -90, 0)}, -30)) \
		.key(1, spun(p(sail, on), 0, {"hip": v(-0.02, 0.70, 0.20), "step_l": v(18, 20, 0), "foot_r": v(0.42, 0.10, 0.12), "step_r": v(20, -10, 0)}, 0)) \
		.key(1.33, spun(p(sail, on), 95, {"hip": v(-0.05, 0.72, 0.32), "step_l": v(26, 110, 0), "foot_r": v(0.04, 0.14, 0.88), "step_r": v(10, 85, 0)}, 40)) \
		.key(1.66, spun(p(sail, on), 190, {"hip": v(-0.06, 0.71, 0.26), "step_l": v(26, 205, 0), "foot_r": v(-0.46, 0.10, 0.24), "step_r": v(10, 180, 0)}, 290)) \
		.key(2, spun(p(plant, on), 262, {"step_l": v(6, 300, 0), "step_r": v(0, 262, 0)}, 350)) \
		.key(2.3, spun(p(plant, on), 288, {"hip": v(0, 0.58, 0.0), "step_l": v(0, 350, 0), "step_r": v(0, 284, 0)}, 360)) \
		.home(wound(r), 0.75) \
		.event(0.95, &"dust", {"bone": &"foot_l", "size": 0.8}).event(2, &"dust", {"bone": &"foot_r", "size": 0.8})


## Special, Bent Reed. The arm is drawn right across to the far hip, the body
## bows over it like a reed in the wind, and as it springs up the arm is flung
## out the other way with the back of the hand leading.
static func _special(c: Dictionary[StringName, RigClip], r: RigPose) -> void:
	var bow: RigPose = p(r, {
		"hip": v(0.09, 0.54, -0.14), "hip_rot": v(12, -100, 6), "trunk": v(26, -34, 16), "look": v(6, 4, 8),
		"foot_l": r.foot_l, "step_l": v(6, -26, 0), "foot_r": r.foot_r, "step_r": v(0, -84, 0),
		"hand_l": v(0.38, -0.26, 0.04), "elbow_l": v(-0.3, -0.3, 1), "aim_l": v(0.9, -0.5, -0.1), "face_l": v(-0.3, 0, -1),
		"hand_r": v(-0.02, 0.14, 0.34), "elbow_r": v(1, -0.4, -0.4), "aim_r": v(-0.7, 0.7, 0.2), "face_r": v(0, 0, 1), "grip_r": &"palm", "expression": &"grit",
	})
	var fling: RigPose = p(r, {
		"hip": v(-0.08, 0.68, 0.20), "hip_rot": v(-4, -20, -8), "trunk": v(-10, 36, -20), "look": v(0, 0, -8),
		"foot_l": v(-0.16, 0, 0.60), "step_l": v(0, 26, 0), "foot_r": r.foot_r, "step_r": v(26, -40, 0),
		"hand_l": v(-0.27, 0.22, 0.38), "elbow_l": v(-0.4, -1, 0.2), "aim_l": v(-0.6, 0.6, 0.9), "face_l": v(0.7, 0.2, 0.6),
		"hand_r": v(0.22, -0.18, -0.42), "elbow_r": v(1, 0.2, -0.3), "aim_r": v(0.5, -0.2, -0.9), "face_r": v(0, -1, -0.2), "grip_r": &"palm", "expression": &"shout",
	})
	var carried: RigPose = p(fling, {
		"hip": v(-0.10, 0.70, 0.16), "hip_rot": v(-4, -8, -8), "trunk": v(-8, 44, -20), "expression": &"fierce",
		"hand_l": v(-0.40, 0.24, 0.18), "aim_l": v(-1, 0.6, 0.2), "face_l": v(0.4, 0, 0.8), "hand_r": v(0.10, -0.30, -0.34),
	})
	c[&"air_bent_reed"] = RigClip.move(&"air_bent_reed").key(0.5, bow).key(1, fling, HIT).key(2.1, carried).home(r, 0.62) \
		.event(1, &"dust", {"bone": &"foot_l", "size": 0.5})


## Signature, Tower Wind. Three steps round a small circle, each quicker than
## the last, and then nothing moves: up on one leg, one palm to the sky and
## one to the floor, while the wind does the work. At the end both hands throw
## it away.
static func _signature(c: Dictionary[StringName, RigClip], r: RigPose) -> void:
	var walk: RigPose = p(r, {
		"hip_rot": v(6, 0, 0), "trunk": v(8, 34, 0), "look": v(4, 0, 0),
		"hand_l": v(-0.34, 0.06, 0.34), "elbow_l": v(-0.6, -1, 0), "aim_l": v(-0.6, 0.9, 0.5), "face_l": v(-0.6, 0, 1),
		"hand_r": v(0.02, -0.12, 0.30), "elbow_r": v(1, -0.6, 0), "aim_r": v(-0.7, 0.7, 0.4), "face_r": v(-0.8, 0, 0.6), "grip_r": &"palm", "expression": &"grit",
	})
	var gathered: RigPose = p(walk, {
		"hip": v(0, 0.52, 0), "hip_rot": v(14, 0, 0), "trunk": v(24, 20, 0),
		"hand_l": v(0.14, -0.32, 0.26), "aim_l": v(0.7, -0.3, 0.6), "face_l": v(0, 1, 0), "elbow_l": v(-1, 0, -0.1),
		"hand_r": v(-0.12, -0.04, 0.32), "aim_r": v(-0.7, 0.2, 0.6), "face_r": v(0, -1, 0),
	})
	var still: RigPose = p(r, {
		"hip": v(-0.05, 0.87, 0.02), "hip_rot": v(-3, -14, 3), "trunk": v(-7, -10, -4), "look": v(-2, 0, 0),
		"foot_l": v(-0.06, 0, 0.03), "step_l": v(0, 8, 0), "foot_r": v(0.08, 0.48, 0.16), "step_r": v(36, -14, 0), "knee_r": v(0.4, 0.5, 1),
		"hand_l": v(-0.05, 0.50, 0.08), "elbow_l": v(-1, 0, 0.3), "aim_l": v(0.9, 0.3, 0.2), "face_l": v(0, 1, 0),
		"hand_r": v(0.20, -0.44, 0.10), "elbow_r": v(1, 0.2, -0.4), "aim_r": v(0.6, 0.1, 0.7), "face_r": v(0, -1, 0), "grip_r": &"palm", "expression": &"calm",
	})
	var draw_in: RigPose = p(still, {
		"hip": v(0, 0.66, -0.04), "hip_rot": v(8, -30, 0), "trunk": v(16, -10, 0), "foot_r": v(0.16, 0.10, -0.24), "step_r": v(16, -44, 0),
		"hand_l": v(0.12, -0.02, 0.24), "aim_l": v(0.6, 1, 0), "face_l": v(0.2, 0, -1), "elbow_l": v(-1, -0.5, 0),
		"hand_r": v(-0.12, -0.08, 0.24), "aim_r": v(-0.6, 1, 0), "face_r": v(-0.2, 0, -1), "elbow_r": v(1, -0.5, 0), "expression": &"grit",
	})
	var throw_: RigPose = p(still, {
		"hip": v(0.03, 0.60, -0.22), "hip_rot": v(4, -20, 0), "trunk": v(4, 10, 0), "look": v(0, 0, 0),
		"step_l": v(0, 12, 0), "foot_r": v(0.20, 0, -0.58), "step_r": v(0, -52, 0),
		"hand_l": v(-0.42, 0.10, 0.26), "aim_l": v(-0.8, 0.8, 0.4), "face_l": v(-0.7, 0, 0.7), "elbow_l": v(-0.4, -1, 0),
		"hand_r": v(0.46, 0.04, 0.14), "aim_r": v(0.8, 0.8, 0.2), "face_r": v(0.9, 0, 0.4), "elbow_r": v(0.4, -1, 0), "grip_l": &"spread", "grip_r": &"spread", "expression": &"shout",
	})
	# While the tower runs the raised palm stirs it round, wider each time. The
	# waist drives that: the hips wind one way and back under the arm, the
	# standing knee gives, and the low palm and the lifted knee swing against it.
	var stir: Callable = func(deg: float, wide: float, turn: float, high: float) -> RigPose:
		var out: Vector3 = swung(v(0, 0, 1), deg)
		var sway: float = (turn + 6.0) / 30.0
		return p(still, {
			"hip": v(-0.05 - 0.03 * out.x, high, 0.02 - 0.03 * out.z), "hip_rot": v(-2, turn, 3), "trunk": v(-6.0 + 8.0 * out.z, -10.0 + 0.5 * turn, -4.0 - 8.0 * out.x),
			"foot_r": v(0.10 - 0.10 * sway, 0.44 + 0.05 * sway, 0.18), "step_r": v(36, -14.0 + 0.6 * turn, 0),
			"hand_l": v(-0.04, 0.43, 0.06) + out * wide, "aim_l": v(0.0, 0.7, 0.0) + swung(out, 90),
			"hand_r": v(0.26 + 0.06 * sway, -0.34 - 0.06 * sway, 0.10 - 0.16 * sway), "aim_r": v(0.7, 0.1, 0.6 - 0.6 * sway), "expression": &"grit",
		})
	# The hips go round a small circle and the body turns once on the way. One
	# foot is always down, and it stays where it was put.
	var a: Vector3 = v(0.16, 0, 0.16)
	var b: Vector3 = v(-0.04, 0, 0.36)
	var mid: Vector3 = still.foot_l
	c[&"air_tower_wind"] = RigClip.move(&"air_tower_wind") \
		.key(0, spun(walk, -80, {"hip": v(0.08, 0.70, -0.16), "foot_l": v(-0.03, 0.10, 0.34), "step_l": v(0, -50, 0), "foot_r": r.foot_r, "step_r": v(0, -70, 0)}, -20)) \
		.key(0.30, spun(walk, 5, {"hip": v(0.17, 0.67, 0.0), "foot_l": a, "step_l": v(0, 10, 0), "foot_r": v(0.18, 0.08, -0.28), "step_r": v(26, -20, 0)}, 0)) \
		.key(0.52, spun(walk, 90, {"hip": v(0.08, 0.65, 0.20), "foot_l": a, "step_l": v(16, 50, 0), "foot_r": b, "step_r": v(0, 90, 0)}, 50)) \
		.key(0.66, spun(walk, 160, {"hip": v(-0.04, 0.63, 0.22), "foot_l": v(0.02, 0.08, 0.10), "step_l": v(20, 140, 0), "foot_r": b, "step_r": v(4, 130, 0)}, 130)) \
		.key(0.82, spun(gathered, 255, {"hip": v(-0.07, 0.54, 0.12), "foot_l": mid, "step_l": v(0, 260, 0), "foot_r": b, "step_r": v(22, 190, 0)}, 335)) \
		.key(1, wound(still), SNAP) \
		.key(1.13, wound(stir.call(90.0, 0.18, 14.0, 0.82)), FLOW).key(1.26, wound(stir.call(180.0, 0.21, 32.0, 0.74)), FLOW) \
		.key(1.39, wound(stir.call(270.0, 0.23, -8.0, 0.81)), FLOW).key(1.51, wound(stir.call(360.0, 0.25, -44.0, 0.88)), FLOW) \
		.key(1.62, wound(stir.call(480.0, 0.26, 6.0, 0.80)), FLOW).key(1.71, wound(stir.call(590.0, 0.23, 26.0, 0.72)), FLOW) \
		.key(1.8, wound(draw_in)).key(2, wound(throw_), SNAP) \
		.key(2.3, wound(p(throw_, {"hip": v(0.02, 0.62, -0.18), "expression": &"fierce"}))).home(wound(r), 0.6) \
		.event(0.30, &"dust", {"bone": &"foot_l", "size": 0.5}).event(0.52, &"dust", {"bone": &"foot_r", "size": 0.6}) \
		.event(0.82, &"dust", {"bone": &"foot_l", "size": 0.8}).event(1, &"dust", {"ahead": 0.0, "size": 1.4}).event(2, &"dust", {"bone": &"foot_r", "size": 1.0})
	# Until the trade's own signature is in the rules, the shared one wears it.
	c[&"slot_signature"] = c[&"air_tower_wind"]


# ---- being hit -----------------------------------------------------------------------

## A blow turns this one round rather than stopping it.
static func _hurt(c: Dictionary[StringName, RigClip], r: RigPose) -> void:
	var give: RigPose = p(r, {
		"hip": v(0.04, 0.72, -0.14), "hip_rot": v(-8, -128, 0), "trunk": v(-10, -26, 8), "look": v(-8, -40, 10),
		"foot_l": v(-0.04, 0, 0.24), "step_l": v(0, -50, 0), "foot_r": v(0.04, 0.05, -0.40), "step_r": v(20, -110, 0),
		"hand_l": v(0.10, 0.0, 0.40), "elbow_l": v(-0.8, -0.4, 0.4), "aim_l": v(0.8, 0.3, 0.6), "face_l": v(0, -1, 0),
		"hand_r": v(0.10, -0.10, -0.42), "elbow_r": v(0.7, -0.2, 0.3), "aim_r": v(0.3, 0.2, -1), "face_r": v(0, -1, 0),
		"grip_l": &"loose", "grip_r": &"loose", "expression": &"pain",
	})
	var pass_: RigPose = p(give, {
		"hip": v(0.02, 0.70, -0.14), "hip_rot": v(0, -100, 0), "trunk": v(4, -8, 2), "look": v(2, 0, 0), "foot_r": v(0.06, 0, -0.42), "step_r": v(0, -92, 0), "step_l": v(0, -26, 0),
		"hand_l": v(0.08, -0.06, 0.38), "hand_r": v(0.12, -0.26, -0.20), "expression": &"grit",
	})
	c[&"hit"] = RigClip.timed(&"hit", 30.0).key(0, give).key(11, pass_).key(30, r)

	# One whole turn, skipping backwards out of it.
	var fold: RigPose = p(give, {
		"hip": v(0, 0.66, -0.20), "hip_rot": v(20, 0, 0), "trunk": v(30, -10, 0), "look": v(20, 0, 0),
		"hand_l": v(-0.10, -0.16, 0.40), "hand_r": v(0.10, -0.20, 0.40), "elbow_l": v(-1, -0.3, 0), "elbow_r": v(1, -0.3, 0), "aim_l": v(0, -0.3, 1), "aim_r": v(0, -0.3, 1),
	})
	var flail: RigPose = p(fold, {
		"hip": v(0.02, 0.80, -0.26), "hip_rot": v(-8, 0, 6), "trunk": v(-14, -16, 8), "look": v(-10, 0, 8),
		"hand_l": v(-0.42, 0.16, 0.08), "hand_r": v(0.42, 0.02, -0.12), "aim_l": v(-1, 0.4, 0.3), "aim_r": v(1, 0, -0.4), "elbow_l": v(-0.4, -0.8, 0), "elbow_r": v(0.4, -0.8, 0),
	})
	c[&"hit_heavy"] = RigClip.timed(&"hit_heavy", 44.0) \
		.key(0, spun(fold, -40, {"foot_l": v(-0.14, 0, 0.12), "step_l": v(0, 0, 0), "foot_r": v(0.14, 0, -0.36), "step_r": v(20, -50, 0)}, 0)) \
		.key(8, spun(flail, -150, {"foot_l": v(0.10, 0.16, -0.10), "step_l": v(30, -110, 0), "foot_r": v(0.06, 0, -0.36), "step_r": v(16, -140, 0)}, -80)) \
		.key(16, spun(flail, -260, {"hip": v(0.02, 0.82, -0.30), "foot_l": v(0.02, 0, -0.42), "step_l": v(10, -230, 0), "foot_r": v(-0.18, 0.16, -0.22), "step_r": v(30, -220, 0)}, -310)) \
		.key(26, spun(p(r, {"hip": v(0.02, 0.62, -0.20), "trunk": v(14, 10, 0), "hand_l": v(-0.16, -0.16, 0.36), "expression": &"grit"}), -360,
			{"foot_l": v(-0.06, 0, 0.18), "step_l": v(0, -360, 0), "foot_r": v(0.14, 0, -0.50), "step_r": v(14, -430, 0)})) \
		.key(44, wound(r, -1.0))

	# Thrown: laid out flat on the wind and turning in it like a seed, fastest
	# at the top, with the legs back underneath for the floor.
	var ball: RigPose = p(fold, {
		"hip": v(0, 0.92, 0), "hip_rot": v(24, 0, 10), "foot_l": v(-0.14, 0.34, 0.34), "foot_r": v(0.16, 0.24, 0.26), "step_l": v(10, 0, 0), "step_r": v(20, 0, 0),
	})
	var laid: RigPose = p(ball, {
		"hip": v(0, 0.95, 0), "hip_rot": v(-54, 0, 14), "trunk": v(-22, 16, 6), "look": v(-34, 0, 6),
		"hand_l": v(-0.44, 0.12, -0.06), "hand_r": v(0.42, 0.18, -0.12), "elbow_l": v(-0.5, 0.2, 0.4), "elbow_r": v(0.5, 0.2, 0.4), "aim_l": v(-1, 0.3, -0.2), "aim_r": v(1, 0.4, -0.3),
		"foot_l": v(-0.20, 0.72, 0.56), "step_l": v(-20, 0, 0), "knee_l": v(-0.2, 1, 0.4), "foot_r": v(0.16, 0.46, 0.44), "step_r": v(-10, 0, 0), "knee_r": v(0.2, 1, 0.4),
	})
	var under: RigPose = p(ball, {
		"hip": v(0, 0.80, 0), "hip_rot": v(8, 0, 0), "trunk": v(18, 10, 0), "look": v(16, 0, 0),
		"hand_l": v(-0.42, 0.14, 0.12), "hand_r": v(0.42, 0.06, -0.08), "aim_l": v(-1, 0.3, 0.2), "aim_r": v(1, 0.2, -0.2),
		"foot_l": v(-0.14, 0.20, 0.32), "foot_r": v(0.16, 0.12, -0.20), "step_r": v(26, -30, 0), "expression": &"grit",
	})
	c[&"flung"] = RigClip.timed(&"flung", 33.0).key(0, ball) \
		.key(8, _aloft(spun(laid, 50), 50)).key(14, _aloft(spun(laid, 110), 110)).key(18, _aloft(spun(laid, 200), 200)) \
		.key(22, _aloft(spun(laid, 285, {"hip_rot": v(-40, 285, 10)}), 285)).key(33, _aloft(spun(under, 330, {}, 360), 330)).within(3.0)

	# Down into the low drop stance, one leg swept out along the floor, and up.
	var drop: RigPose = p(r, {
		"hip": v(0.10, 0.36, -0.16), "hip_rot": v(18, -40, 0), "trunk": v(24, 10, -6), "look": v(-4, 0, 0),
		"foot_l": v(-0.24, 0, 0.50), "step_l": v(0, -30, 0), "foot_r": v(0.20, 0, -0.22), "step_r": v(10, -48, 0), "knee_r": v(0.8, 0.4, 0.5),
		"hand_l": v(-0.10, -0.30, 0.40), "aim_l": v(-0.1, -0.3, 1), "face_l": v(0, -1, 0), "elbow_l": v(-1, 0.1, 0),
		"hand_r": v(0.32, 0.24, -0.30), "aim_r": v(0.5, 0.8, -0.6), "face_r": v(0.4, 0, -1), "elbow_r": v(0.7, -0.6, 0), "grip_r": &"palm", "expression": &"grit",
	})
	c[&"land"] = RigClip.timed(&"land", 20.0).key(0, drop, HIT).key(8, p(drop, {"hip": v(0.06, 0.42, -0.08), "hand_l": v(-0.06, -0.10, 0.46)})).key(20, r).within(5.0) \
		.event(1, &"dust", {"bone": &"foot_l", "size": 0.7}).event(1, &"dust", {"bone": &"foot_r", "size": 0.6})

	# Flat on the back from a big throw. It lands as everybody does, but the
	# legs come round instead of down: one whole turn on the way up, over a
	# planted hand, and into the stance.
	var slap: RigPose = c[&"crash"].sample(0)
	var open_legs: RigPose = p(slap, {
		"hip": v(0, 0.21, 0.0), "hip_rot": v(-92, 0, 0), "trunk": v(26, 0, 0), "look": v(-34, 0, 0),
		"foot_l": v(-0.52, 0.66, 0.26), "step_l": v(-24, 30, 0), "knee_l": v(-0.8, 1, 0.1), "foot_r": v(0.26, 0.86, 0.12), "step_r": v(-14, -14, 0), "expression": &"grit",
	})
	var scythe: RigPose = p(slap, {
		"hip": v(0.02, 0.20, 0.0), "hip_rot": v(-34, 0, 10), "trunk": v(30, 14, -4), "look": v(0, 0, 0),
		"hand_l": v(-0.30, 0.06, 0.30), "aim_l": v(-0.8, 0.4, 0.6), "face_l": v(0, -1, 0), "elbow_l": v(-0.8, -0.5, 0),
		"hand_r": v(0.26, -0.38, -0.18), "aim_r": v(0.7, -0.3, -0.7), "face_r": v(0, -1, 0), "elbow_r": v(0.7, 0.2, -0.8),
		"foot_l": v(-0.34, 0.16, 0.52), "step_l": v(-4, 16, 0), "knee_l": v(-0.4, 1, 0.3), "foot_r": v(0.28, 0.12, 0.26), "step_r": v(24, -30, 0), "knee_r": v(0.9, 0.8, 0.3),
		"grip_l": &"palm", "grip_r": &"palm", "expression": &"grit",
	})
	# Halfway round the legs are still out in front, not through the body.
	var swinging: RigPose = p(scythe, {
		"hip": v(0.01, 0.20, 0.0), "hip_rot": v(-60, 0, 6), "trunk": v(30, 8, -2),
		"foot_l": v(-0.40, 0.42, 0.62), "step_l": v(-14, 20, 0), "foot_r": v(0.26, 0.46, 0.56), "step_r": v(4, -20, 0), "knee_r": v(0.5, 1, 0.2),
	})
	var coming_up: RigPose = p(scythe, {
		"hip": v(0.02, 0.44, 0.0), "hip_rot": v(18, 0, 6), "trunk": v(26, 10, -6),
		"hand_l": v(-0.36, 0.08, 0.20), "hand_r": v(0.24, -0.46, 0.0), "aim_r": v(0.7, -0.7, -0.2),
		"foot_l": v(-0.20, 0.0, 0.26), "step_l": v(0, 8, 0), "knee_l": v(-0.3, 0.4, 1), "foot_r": v(0.20, 0.06, -0.20), "step_r": v(30, -40, 0), "knee_r": v(0.6, 0.2, 0.8),
	})
	c[&"crash"] = RigClip.timed(&"crash", 30.0).key(0, slap, HIT).key(5, open_legs) \
		.key(8.5, _aloft(spun(swinging, 62, {}, 24), 62)).key(12, _aloft(spun(scythe, 130, {}, 60), 130)).key(19, _aloft(spun(coming_up, 270, {}, 330), 270)) \
		.key(30, wound(r)).within(2.0).with_legs() \
		.event(1, &"thud", {"size": 0.6}).event(12, &"dust", {"ahead": 0.0, "size": 0.7}).event(19, &"dust", {"bone": &"foot_l", "size": 0.5})
