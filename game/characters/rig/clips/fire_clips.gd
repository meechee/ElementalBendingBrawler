class_name FireClips
extends ClipSet
## The Emberwright. Body mechanics from Northern Shaolin: long low stances,
## straight lines from the back heel to the fist, and the legs as the longest
## weapon there is. Everything goes forward. What the hands do between blows
## is pull back to load the next one, like the handle of a bellows. The
## choreography is this game's own.
##
## The lights and Kiln Door keep their own legs (with_legs): a kick that
## borrowed the legs of the run would not be a kick.


static func ready() -> RigPose:
	# Long and side-on, the lead leg reaching at the opponent and the weight
	# coiled over the back one. The lead palm is out like a hand held up to a
	# hot door; the rear fist hangs behind, loaded.
	return p(null, {
		"hip": v(0.0, 0.53, -0.07), "hip_rot": v(3, -52, -3), "trunk": v(4, 14, -4), "look": v(3, 0, 0),
		"foot_l": v(-0.14, 0, 0.62), "step_l": v(0, -4, 0), "knee_l": v(-0.35, 0, 1),
		"foot_r": v(0.20, 0, -0.50), "step_r": v(0, -62, 0), "knee_r": v(1, 0, 0.35),
		"hand_l": v(-0.02, -0.05, 0.475), "elbow_l": v(-0.5, -1, 0), "aim_l": v(0.05, 1, 0.15), "face_l": v(0.05, -0.1, 1),
		"hand_r": v(0.21, -0.20, -0.36), "elbow_r": v(0.5, -0.9, -0.4), "aim_r": v(0.35, -0.3, -0.5), "face_r": v(0.1, 0.2, 1),
		"grip_l": &"palm", "grip_r": &"fist", "expression": &"fierce",
	})


static func stride() -> RigStride:
	# Up on the balls of the feet, long and bounding: a good deal of a run is
	# spent with neither foot down.
	var s := RigStride.new()
	s.speeds = PackedFloat32Array([0.0, 2.0, 5.5, 8.6])
	s.step = PackedFloat32Array([0.42, 0.78, 1.58, 2.20])
	s.down = PackedFloat32Array([0.68, 0.56, 0.35, 0.28])
	s.width = PackedFloat32Array([0.18, 0.14, 0.095, 0.075])
	s.lift = PackedFloat32Array([0.08, 0.13, 0.24, 0.32])
	s.kick = PackedFloat32Array([18.0, 34.0, 70.0, 88.0])
	s.push = PackedFloat32Array([24.0, 38.0, 54.0, 60.0])
	s.toes_out = 5.0
	s.reach = 0.47
	return s


static func build() -> Dictionary[StringName, RigClip]:
	var r: RigPose = ready()
	var c: Dictionary[StringName, RigClip] = reactions(r)
	# A light bounce over the front foot, twice as quick as anyone else's
	# breath, and a pull of the rear fist on every second one.
	var dip: RigPose = p(r, {"hip": v(0.0, 0.503, -0.045), "trunk": v(7, 11, -5), "hand_l": v(-0.02, -0.075, 0.465), "hand_r": v(0.21, -0.225, -0.34)})
	var load_up: RigPose = p(r, {"hip": v(0.0, 0.545, -0.085), "trunk": v(2, 9, -3), "hand_l": v(-0.01, -0.035, 0.485), "hand_r": v(0.18, -0.16, -0.385)})
	c[&"idle"] = RigClip.timed(&"idle", 80.0, true).key(0, r).key(18, dip).key(40, r).key(58, p(dip, {"hip": v(0.0, 0.51, -0.05)})).key(70, load_up)
	c[&"run"] = _bound(r)
	_guard(c, r)
	_reactions(c, r)
	_light(c, r)
	_heavy(c, r)
	_volley(c, r)
	_jump(c, r)
	_signature(c, r)
	FireScenes.add(c, r)
	return c


## Long bounding strides, pitched well forward, the fists low and swept back
## so that the whole body is one line from the heel to the crown.
static func _bound(r: RigPose) -> RigClip:
	var contact: RigPose = p(null, {
		"hip": v(0, 0.80, 0), "hip_rot": v(15, 14, 0), "trunk": v(14, -32, 0), "look": v(-2, 0, 0),
		"foot_r": v(0.09, 0.02, 0.46), "step_r": v(-14, -4, 0), "foot_l": v(-0.09, 0.16, -0.56), "step_l": v(66, 4, 0),
		"hand_l": v(0.05, -0.24, 0.24), "elbow_l": v(-0.6, -0.4, -1), "aim_l": v(0.25, 0.35, 1), "face_l": v(1, 0, 0),
		"hand_r": v(0.13, -0.26, -0.36), "elbow_r": v(0.6, 0.4, -0.8),
		"grip_l": &"fist", "grip_r": &"fist", "expression": r.expression,
	})
	var down: RigPose = p(contact, {
		"hip": v(0.01, 0.745, 0), "hip_rot": v(17, 7, 0), "trunk": v(18, -18, 0),
		"foot_r": v(0.09, 0, 0.14), "step_r": v(0, -4, 0), "foot_l": v(-0.09, 0.42, -0.40), "step_l": v(88, 4, 0),
		"hand_l": v(-0.02, -0.32, 0.12), "hand_r": v(0.12, -0.33, -0.22),
	})
	var passing: RigPose = p(contact, {
		"hip": v(0.01, 0.80, 0), "hip_rot": v(14, -4, 0), "trunk": v(14, 4, 0),
		"foot_r": v(0.09, 0.0, -0.20), "step_r": v(24, -4, 0), "foot_l": v(-0.09, 0.34, 0.16), "step_l": v(30, 4, 0),
		"hand_l": v(-0.08, -0.38, -0.10), "elbow_l": v(-0.7, 0.2, -1), "hand_r": v(0.07, -0.35, -0.04), "elbow_r": v(0.7, 0.0, -1),
	})
	var fly: RigPose = p(contact, {
		"hip": v(0, 0.875, 0), "hip_rot": v(12, -13, 0), "trunk": v(11, 26, 0),
		"foot_r": v(0.09, 0.10, -0.52), "step_r": v(62, -4, 0), "foot_l": v(-0.09, 0.30, 0.44), "step_l": v(-10, 4, 0),
		"hand_l": v(-0.13, -0.29, -0.31), "elbow_l": v(-0.6, 0.4, -0.8), "hand_r": v(-0.03, -0.27, 0.16), "elbow_r": v(0.6, -0.3, -1),
	})
	var c: RigClip = RigClip.timed(&"run", 40.0, true)
	var seq: Array[RigPose] = [contact, down, passing, fly]
	for i: int in 4:
		c.key(i * 5.0, seq[i], FLOW)
		c.key(20.0 + i * 5.0, seq[i].mirrored(), FLOW)
	return c.event(5.0, &"step", {"bone": &"foot_r"}).event(25.0, &"step", {"bone": &"foot_l"})


## Guard, Backdraft: the forearms cross in front of the face, then whip open
## as the front foot stamps, and the two palms hold the door of heat ajar.
static func _guard(c: Dictionary[StringName, RigClip], r: RigPose) -> void:
	var cross: RigPose = p(r, {
		"hip": v(0.02, 0.64, -0.10), "hip_rot": v(4, -26, 0), "trunk": v(10, 10, 0), "look": v(8, 0, 0),
		"foot_l": v(-0.16, 0.20, 0.40), "step_l": v(-18, 0, 0),
		"hand_l": v(0.20, 0.0, 0.27), "aim_l": v(0.5, 1, 0.1), "face_l": v(0.2, 0, -1), "elbow_l": v(-0.8, -1, 0),
		"hand_r": v(-0.20, 0.0, 0.32), "aim_r": v(-0.5, 1, 0.1), "face_r": v(-0.2, 0, -1), "elbow_r": v(0.8, -1, 0),
		"grip_l": &"fist", "grip_r": &"fist", "expression": &"grit",
	})
	var open: RigPose = p(r, {
		"hip": v(0.0, 0.54, 0.03), "hip_rot": v(8, -22, 0), "trunk": v(12, 12, 0), "look": v(6, 0, 0),
		"foot_l": v(-0.18, 0, 0.60), "step_l": v(0, 0, 0), "foot_r": v(0.20, 0, -0.50), "step_r": v(0, -56, 0),
		"hand_l": v(-0.17, 0.06, 0.38), "aim_l": v(-0.35, 1, 0.1), "face_l": v(0.1, -0.05, 1), "elbow_l": v(-0.8, -1, 0),
		"hand_r": v(0.13, -0.02, 0.36), "aim_r": v(0.4, 1, 0.1), "face_r": v(-0.1, -0.05, 1), "elbow_r": v(0.9, -1, 0),
		"grip_l": &"palm", "grip_r": &"palm", "expression": &"grit",
	})
	var held: RigPose = p(open, {"hip": v(0.0, 0.552, 0.02), "trunk": v(10, 12, 0), "hand_l": v(-0.15, 0.05, 0.40), "hand_r": v(0.11, -0.03, 0.385)})
	c[&"guard"] = RigClip.timed(&"guard", 16.0).key(0, cross).key(5, open, HIT).key(16, held, FLOW) \
		.event(5, &"dust", {"bone": &"foot_l", "size": 0.45})


## Knocked about, an Emberwright's fists come straight back up. A heavy blow
## skids them backward still in the stance, one hand brushing the floor.
static func _reactions(c: Dictionary[StringName, RigClip], r: RigPose) -> void:
	var snap_back: RigPose = p(r, {
		"hip": v(0.02, 0.70, -0.12), "hip_rot": v(-12, -30, 4), "trunk": v(-20, 4, 6), "look": v(-20, 24, 10),
		"hand_l": v(-0.22, -0.12, 0.26), "hand_r": v(0.24, -0.22, -0.08), "elbow_l": v(-1, -0.4, 0), "elbow_r": v(1, -0.3, -0.3),
		"aim_l": v(-0.3, 0.4, 0.5), "aim_r": v(0, 0, 0), "face_l": v(0, 0, 0), "face_r": v(0, 0, 0),
		"foot_l": v(-0.16, 0, 0.42), "step_l": v(-8, 0, 0), "foot_r": v(0.22, 0, -0.46),
		"grip_l": &"loose", "grip_r": &"loose", "expression": &"pain",
	})
	var fists_up: RigPose = p(r, {
		"hip": v(0.0, 0.60, -0.07), "hip_rot": v(2, -40, 0), "trunk": v(6, 14, 0), "look": v(6, 4, 0),
		"hand_l": v(0.03, -0.02, 0.32), "aim_l": v(0.1, 1, 0.3), "face_l": v(0.8, 0, -0.3), "hand_r": v(-0.08, -0.06, 0.22), "elbow_r": v(0.7, -1, 0), "aim_r": v(0, 1, 0.3), "face_r": v(-0.8, 0, -0.3),
		"foot_l": v(-0.16, 0, 0.42), "foot_r": v(0.22, 0, -0.46), "grip_l": &"fist", "expression": &"grit",
	})
	c[&"hit"] = RigClip.timed(&"hit", 30.0).key(0, snap_back).key(13, fists_up, FLOW).key(30, p(r, {"foot_l": v(-0.16, 0, 0.42), "foot_r": v(0.22, 0, -0.46)}), FLOW)

	var fold: RigPose = p(r, {
		"hip": v(0.0, 0.66, -0.20), "hip_rot": v(20, -16, 0), "trunk": v(34, -6, 0), "look": v(30, 0, 0),
		"hand_l": v(0.12, -0.28, 0.26), "hand_r": v(-0.10, -0.28, 0.24), "elbow_l": v(-1, -0.3, -0.2), "elbow_r": v(1, -0.3, -0.2),
		"aim_l": v(0, 0, 0), "aim_r": v(0, 0, 0), "face_l": v(0, 0, 0), "face_r": v(0, 0, 0),
		"foot_l": v(-0.18, 0, 0.26), "foot_r": v(0.22, 0.06, -0.46), "step_r": v(30, -50, 0),
		"grip_l": &"loose", "grip_r": &"loose", "expression": &"pain",
	})
	var skid: RigPose = p(r, {
		"hip": v(0.03, 0.44, -0.12), "hip_rot": v(20, -44, 0), "trunk": v(32, -4, 6), "look": v(4, 2, 0),
		"foot_l": v(-0.20, 0, 0.50), "step_l": v(0, -6, 0), "foot_r": v(0.26, 0, -0.46), "step_r": v(24, -52, 0), "knee_r": v(1, 0, 0.6),
		"hand_l": v(-0.05, -0.49, 0.10), "aim_l": v(-0.2, -0.8, 0.6), "face_l": v(0, -0.6, -0.8), "elbow_l": v(-1, 0.1, -0.2), "grip_l": &"spread",
		"hand_r": v(0.32, 0.12, -0.28), "elbow_r": v(0.6, 0.2, -1), "aim_r": v(0, 0, 0), "face_r": v(0, 0, 0), "grip_r": &"fist", "expression": &"grit",
	})
	var rise: RigPose = p(fists_up, {"hip": v(0.0, 0.55, -0.05), "foot_l": v(-0.20, 0, 0.50), "foot_r": v(0.24, 0, -0.46), "step_r": v(0, -56, 0)})
	c[&"hit_heavy"] = RigClip.timed(&"hit_heavy", 44.0).key(0, fold).key(11, skid, FLOW).key(24, p(skid, {"hip": v(0.03, 0.46, -0.10), "hand_l": v(-0.05, -0.48, 0.16)}), FLOW) \
		.key(36, rise, FLOW).key(44, p(r, {"foot_l": v(-0.20, 0, 0.50), "foot_r": v(0.24, 0, -0.46)}), FLOW).event(9, &"dust", {"bone": &"foot_r", "size": 0.6})

	# Down out of the air into the drop stance: folded over one leg, the other
	# one swept out straight ahead.
	c[&"land"] = RigClip.timed(&"land", 20.0).key(0, drop(r), HIT).key(7, p(drop(r), {"hip": v(0.04, 0.35, -0.17)})).key(20, r, FLOW).within(5.0) \
		.event(1, &"dust", {"bone": &"foot_r", "size": 0.8})


## The drop stance: seated on the back heel, the front leg flat out along the
## floor, one palm following it and the other arm swept up behind.
static func drop(r: RigPose) -> RigPose:
	return p(r, {
		"hip": v(0.04, 0.33, -0.18), "hip_rot": v(14, -52, -4), "trunk": v(24, 10, -8), "look": v(0, 0, 0),
		"foot_l": v(-0.14, 0, 0.54), "step_l": v(0, -20, 0), "knee_l": v(-0.3, 1, 0.3),
		"foot_r": v(0.24, 0, -0.24), "step_r": v(4, -66, 0), "knee_r": v(1, 0.5, 0.2),
		"hand_l": v(-0.04, -0.26, 0.42), "aim_l": v(0, 0.3, 1), "face_l": v(-0.2, -1, 0.2), "elbow_l": v(-0.8, -0.2, -0.3), "grip_l": &"palm",
		"hand_r": v(0.22, 0.28, -0.32), "aim_r": v(0.3, 0.8, -0.4), "face_r": v(0.2, 0.2, -1), "elbow_r": v(0.6, -0.3, -1), "grip_r": &"palm",
		"expression": &"fierce",
	})


## Light, Bellows Combo. A lunge punch from the bow stance, a reverse punch
## with the hips thrown square behind it, and a front kick that comes up
## through the place the fists were. The arm that is not striking is hauled
## back as hard as the other goes out. The floor goes by under a lunge, so
## the back foot is written sliding back to stay where it is.
static func _light(c: Dictionary[StringName, RigClip], r: RigPose) -> void:
	var draw: RigPose = p(r, {
		"hip": v(0.03, 0.61, -0.11), "hip_rot": v(0, -34, 2), "trunk": v(2, 2, 2),
		"foot_l": v(-0.13, 0.17, 0.36), "step_l": v(-10, -2, 0), "foot_r": v(0.18, 0, -0.26), "step_r": v(0, -56, 0),
		"hand_l": v(-0.04, -0.20, -0.02), "elbow_l": v(-0.7, 0.1, -1), "aim_l": v(0.1, 0.2, 1), "face_l": v(0.3, 1, 0), "grip_l": &"fist",
		"hand_r": v(-0.10, -0.05, 0.36), "elbow_r": v(0.7, -1, 0), "aim_r": v(-0.2, 1, 0.3), "face_r": v(0, 0, 1), "grip_r": &"palm", "expression": &"grit",
	})
	var lunge: RigPose = p(r, {
		"hip": v(-0.02, 0.50, 0.19), "hip_rot": v(10, -58, -8), "trunk": v(8, -16, -10), "look": v(2, 4, 0),
		"foot_l": v(-0.14, 0, 0.78), "step_l": v(0, 0, 0), "knee_l": v(-0.3, 0, 1), "foot_r": v(0.18, 0, -0.44), "step_r": v(12, -48, 0), "knee_r": v(0.7, 0, 0.8),
		"hand_l": v(0.03, 0.03, 0.53), "aim_l": v(0, 0.03, 1), "face_l": v(0.5, -1, 0), "elbow_l": v(-0.7, -1, 0), "grip_l": &"fist",
		"hand_r": v(0.13, 0.06, -0.24), "elbow_r": v(1, 0.35, -0.8), "aim_r": v(-0.3, 0.3, 1), "face_r": v(0, -1, 0), "grip_r": &"fist", "expression": &"shout",
	})
	var lunge_on: RigPose = p(lunge, {"hip": v(-0.02, 0.505, 0.12), "foot_l": v(-0.14, 0, 0.68), "foot_r": v(0.18, 0, -0.54), "step_r": v(14, -46, 0), "expression": &"fierce"})
	c[&"fire_bellows_combo"] = RigClip.move(&"fire_bellows_combo").key(0, draw).key(1, lunge, HIT).key(2.0, lunge_on, FLOW).home(r, 0.6).with_legs() \
		.event(1, &"flame_jet", {"bone": &"hand_l"})

	# The front foot is the post now. The hips wind the other way, then pass it.
	var wind: RigPose = p(lunge, {
		"hip": v(0.02, 0.555, 0.02), "hip_rot": v(4, -66, 0), "trunk": v(4, -20, 2), "look": v(4, 6, 0),
		"foot_l": v(-0.15, 0.03, 0.56), "foot_r": v(0.18, 0, -0.40), "step_r": v(4, -56, 0),
		"hand_r": v(0.10, -0.24, -0.20), "elbow_r": v(0.6, 0.1, -1), "aim_r": v(-0.1, 0.2, 1), "face_r": v(-0.2, 1, 0),
		"hand_l": v(0.10, -0.02, 0.40), "aim_l": v(0.5, 0.8, 0.4), "face_l": v(0.2, 0, 1), "grip_l": &"palm", "expression": &"grit",
	})
	var reverse: RigPose = p(r, {
		"hip": v(-0.01, 0.51, 0.21), "hip_rot": v(14, 26, 0), "trunk": v(14, 26, 0), "look": v(0, 0, 0),
		"foot_l": v(-0.16, 0, 0.66), "step_l": v(0, 4, 0), "knee_l": v(-0.35, 0, 1), "foot_r": v(0.17, 0, -0.44), "step_r": v(30, -18, 0), "knee_r": v(0.3, -0.2, 1),
		"hand_r": v(-0.09, 0.03, 0.53), "aim_r": v(0, 0.03, 1), "face_r": v(-0.4, -1, 0), "elbow_r": v(0.8, -1, 0), "grip_r": &"fist",
		"hand_l": v(-0.08, -0.18, -0.22), "elbow_l": v(-0.7, 0.3, -1), "aim_l": v(0.1, 0.2, 1), "face_l": v(0.2, 1, 0), "grip_l": &"fist", "expression": &"shout",
	})
	var reverse_on: RigPose = p(reverse, {"hip": v(-0.01, 0.515, 0.15), "foot_l": v(-0.16, 0, 0.56), "foot_r": v(0.17, 0, -0.54), "step_r": v(34, -18, 0), "expression": &"fierce"})
	c[&"fire_bellows_combo:2"] = RigClip.move(&"fire_bellows_combo:2").key(0.3, wind).key(1, reverse, HIT).key(2.0, reverse_on, FLOW).home(r, 0.6).with_legs() \
		.event(1, &"flame_jet", {"bone": &"hand_r"})

	# The knee comes up first and says nothing. Then the shin.
	var knee: RigPose = p(r, {
		"hip": v(-0.05, 0.80, 0.06), "hip_rot": v(-2, 14, 3), "trunk": v(10, 0, 0), "look": v(4, 0, 0),
		"foot_l": v(-0.11, 0, 0.14), "step_l": v(0, 26, 0), "knee_l": v(-0.4, 0, 1), "foot_r": v(0.09, 0.50, 0.12), "step_r": v(24, -4, 0), "knee_r": v(0.1, 0.8, 1),
		"hand_l": v(0.04, -0.06, 0.32), "elbow_l": v(-0.8, -1, 0), "aim_l": v(0.2, 1, 0.4), "face_l": v(1, 0, 0), "grip_l": &"fist",
		"hand_r": v(0.0, -0.10, 0.28), "elbow_r": v(0.8, -1, 0), "aim_r": v(-0.2, 1, 0.4), "face_r": v(-1, 0, 0), "grip_r": &"fist", "expression": &"grit",
	})
	var front_kick: RigPose = p(knee, {
		"hip": v(-0.04, 0.84, 0.12), "hip_rot": v(-20, 22, 4), "trunk": v(-4, -8, 0), "look": v(6, 0, 0),
		"foot_l": v(-0.11, 0, 0.06), "step_l": v(8, 34, 0), "foot_r": v(0.03, 1.10, 0.80), "step_r": v(-42, 0, 0), "knee_r": v(0, 1, 0.3),
		"hand_l": v(-0.20, -0.22, -0.26), "elbow_l": v(-0.8, 0.2, -1), "aim_l": v(0, 0, 0), "face_l": v(0, 0, 0),
		"hand_r": v(0.26, -0.30, -0.16), "elbow_r": v(0.9, 0.1, -1), "aim_r": v(0, 0, 0), "face_r": v(0, 0, 0), "expression": &"shout",
	})
	var fold_leg: RigPose = p(knee, {"hip": v(-0.05, 0.78, 0.10), "hip_rot": v(-4, 16, 3), "foot_l": v(-0.11, 0, -0.10), "foot_r": v(0.07, 0.60, 0.30), "step_r": v(4, -4, 0),
		"hand_l": v(-0.10, -0.24, 0.10), "hand_r": v(0.14, -0.26, 0.06), "expression": &"fierce"})
	# The kicking leg snaps back to where it came from, so the next step is
	# the front foot going forward again.
	var step_down: RigPose = p(r, {"hip": v(0.0, 0.67, -0.10), "hip_rot": v(6, -30, 0), "trunk": v(8, 6, -2), "foot_l": v(-0.12, 0, -0.06), "step_l": v(10, 4, 0),
		"foot_r": v(0.18, 0, -0.46), "step_r": v(24, -50, 0), "hand_l": v(-0.03, -0.10, 0.36), "hand_r": v(0.18, -0.24, -0.14)})
	c[&"fire_bellows_combo:3"] = RigClip.move(&"fire_bellows_combo:3").key(0.5, knee).key(1, front_kick, HIT).key(2.05, fold_leg, FLOW).key(2.6, step_down, FLOW).home(r, 0.6).with_legs() \
		.event(1, &"flame_jet", {"bone": &"foot_r"})


## Heavy, Kiln Door. Wind up over the front foot, turn the back on the
## opponent with the knee folded, look for them over the far shoulder, and
## let the heel come round. The spin is one circle that never stops, so
## there is no key that the leg arrives at: the blow is where it passes.
## Poses are written as the body sees them; `turn` carries them round, and
## the front foot stays near the middle because that is what it turns on.
static func _heavy(c: Dictionary[StringName, RigClip], r: RigPose) -> void:
	var post: Dictionary = {"foot_l": v(-0.03, 0, 0.0), "step_l": v(16, 6, 0), "knee_l": v(-0.3, 0, 1)}
	var wind: RigPose = p(r, {
		"hip": v(0.0, 0.54, -0.02), "hip_rot": v(12, -14, 0), "trunk": v(16, 34, 0), "look": v(6, -10, 0), "turn": 14.0,
		"foot_l": v(-0.08, 0, 0.18), "step_l": v(0, 0, 0), "foot_r": v(0.20, 0, -0.50), "step_r": v(18, -46, 0),
		"hand_r": v(-0.18, -0.10, 0.34), "elbow_r": v(1, -0.4, 0), "aim_r": v(-0.6, 0.4, 0.8), "face_r": v(-0.4, 0, -1),
		"hand_l": v(-0.30, 0.02, -0.12), "elbow_l": v(-0.7, 0.1, -1), "aim_l": v(-0.6, 0.3, -0.4), "face_l": v(0, 0, 0), "grip_l": &"loose", "grip_r": &"loose", "expression": &"grit",
	})
	var step_in: RigPose = p(wind, post).copy()
	step_in = p(step_in, {
		"hip": v(-0.02, 0.68, 0.0), "hip_rot": v(10, -20, 0), "trunk": v(14, -6, 0), "look": v(4, 44, 0), "turn": -46.0,
		"foot_r": v(0.14, 0.12, -0.36), "step_r": v(48, -20, 0), "knee_r": v(0.4, 0, 1),
		"hand_r": v(0.02, -0.16, 0.30), "hand_l": v(0.02, -0.14, 0.28), "elbow_l": v(-1, -0.4, -0.2), "elbow_r": v(1, -0.4, -0.2), "aim_l": v(0.4, 0.8, 0.6), "aim_r": v(-0.4, 0.8, 0.6),
	})
	var chamber: RigPose = p(step_in, {
		"hip": v(-0.03, 0.80, 0.0), "hip_rot": v(8, -20, -8), "trunk": v(18, -14, -4), "look": v(6, -58, 0), "turn": -150.0, "step_l": v(24, 10, 0),
		"foot_r": v(0.20, 0.52, 0.10), "step_r": v(-6, -40, 0), "knee_r": v(0.6, 0.6, 1),
		"hand_l": v(0.12, -0.12, 0.26), "hand_r": v(-0.10, -0.16, 0.26), "face_l": v(0.4, 0, -1), "grip_l": &"fist", "grip_r": &"fist",
	})
	var reach_out: RigPose = p(chamber, {
		"hip": v(-0.05, 0.84, 0.0), "hip_rot": v(4, -20, -26), "trunk": v(8, -14, -12), "look": v(2, -76, -6), "turn": -214.0,
		"foot_r": v(0.52, 0.86, 0.10), "step_r": v(-10, -30, 40), "knee_r": v(0.5, 0.9, 0.7),
		"hand_l": v(-0.16, -0.06, 0.30), "hand_r": v(0.16, -0.24, 0.20), "aim_l": v(0, 0, 0), "aim_r": v(0, 0, 0), "face_l": v(0, 0, 0), "face_r": v(0, 0, 0), "expression": &"shout",
	})
	var heel: RigPose = p(reach_out, {
		"hip": v(-0.07, 0.85, 0.0), "hip_rot": v(0, -14, -36), "trunk": v(2, -10, -14), "look": v(0, -84, -10), "turn": -272.0,
		"foot_r": v(0.76, 1.12, 0.0), "step_r": v(-8, -14, 62), "knee_r": v(0.3, 1, 0.5),
		"hand_l": v(-0.42, 0.0, 0.16), "elbow_l": v(-0.4, -0.8, -0.6), "hand_r": v(0.34, -0.20, -0.18), "elbow_r": v(0.5, 0.3, -1),
	})
	var past: RigPose = p(heel, {
		"hip": v(-0.05, 0.82, 0.0), "hip_rot": v(4, -24, -26), "trunk": v(6, 0, -10), "look": v(2, -40, -4), "turn": -330.0,
		"foot_r": v(0.60, 0.82, -0.24), "step_r": v(8, -40, 34), "knee_r": v(0.8, 0.5, 0.5),
		"hand_l": v(-0.30, -0.04, 0.26), "hand_r": v(0.32, -0.16, -0.24),
	})
	# The heel comes down behind and the body sinks over it: the stance again,
	# lower and wider, with the last of the turn still running out of it.
	var set_down: RigPose = p(r, {
		"hip": v(0.02, 0.51, -0.06), "hip_rot": v(8, -44, -2), "trunk": v(14, -6, -2), "look": v(4, -4, 0), "turn": -356.0,
		"foot_l": v(-0.05, 0, 0.26), "step_l": v(0, -4, 0), "foot_r": v(0.24, 0, -0.46), "step_r": v(6, -64, 0),
		"hand_l": v(-0.10, -0.06, 0.42), "hand_r": v(0.26, -0.10, -0.32), "grip_l": &"palm", "expression": &"fierce",
	})
	# The turn is not spent when the foot lands. It runs on up through the
	# hips into the arms, which go round once more and close like the door.
	var sunk: RigPose = p(set_down, {"hip": v(0.03, 0.45, -0.10), "hip_rot": v(10, -62, -5), "trunk": v(18, -22, -6), "look": v(2, 22, 0), "turn": -360.0,
		"hand_l": v(-0.34, -0.20, 0.18), "aim_l": v(-0.5, 0.2, 0.8), "face_l": v(0, -1, 0.3), "hand_r": v(0.34, 0.10, -0.26), "elbow_r": v(0.6, 0.2, -1)})
	var swing: RigPose = p(sunk, {"hip": v(-0.02, 0.50, 0.08), "hip_rot": v(9, -18, 0), "trunk": v(15, 30, 2), "look": v(2, -8, 0),
		"foot_l": v(-0.10, 0.05, 0.44), "step_l": v(-8, -4, 0), "step_r": v(20, -46, 0),
		"hand_l": v(-0.10, -0.22, 0.06), "elbow_l": v(-1, 0, -0.5), "aim_l": v(0.2, 0.4, 1), "face_l": v(0.4, 0.8, 0), "hand_r": v(-0.06, 0.02, 0.42), "elbow_r": v(1, -0.5, 0), "aim_r": v(-0.4, 0.9, 0.3), "face_r": v(0, 0, 1), "grip_r": &"palm"})
	c[&"fire_kiln_door"] = RigClip.move(&"fire_kiln_door").key(0, wind).key(0.35, step_in, FLOW).key(0.65, chamber, FLOW).key(0.85, reach_out, FLOW) \
		.key(1, heel, FLOW).key(1.3, past, FLOW).key(1.62, set_down, FLOW).key(2.0, sunk, FLOW).key(2.45, swing, FLOW).home(r, 0.7).with_legs() \
		.event(1, &"flame_sweep", {"bone": &"foot_r"}).event(1.62, &"dust", {"bone": &"foot_r", "size": 0.7})


## Special, Spark Volley. Four punches off alternate hands, five ticks each,
## walking forward if the player does. The chest is the crank and the arms
## are the rods: each fist goes out because the other one comes back.
static func _volley(c: Dictionary[StringName, RigClip], r: RigPose) -> void:
	var load_up: RigPose = p(r, {
		"hip": v(0.02, 0.575, -0.09), "hip_rot": v(4, -30, 0), "trunk": v(4, 24, 0),
		"hand_l": v(-0.05, -0.18, -0.10), "elbow_l": v(-0.7, 0.2, -1), "aim_l": v(0.1, 0.2, 1), "face_l": v(0.3, 1, 0), "grip_l": &"fist",
		"hand_r": v(-0.02, -0.10, 0.28), "elbow_r": v(0.8, -0.8, -0.2), "aim_r": v(-0.1, 0.4, 1), "face_r": v(-1, 0, 0), "expression": &"grit",
	})
	var lead: RigPose = p(load_up, {
		"hip": v(-0.01, 0.53, 0.09), "hip_rot": v(9, -40, 0), "trunk": v(10, -26, 0), "look": v(2, 0, 0),
		"foot_l": v(-0.16, 0, 0.66), "foot_r": v(0.20, 0, -0.46), "step_r": v(14, -46, 0),
		"hand_l": v(0.05, 0.03, 0.52), "aim_l": v(0, 0.03, 1), "face_l": v(0.6, -1, 0), "elbow_l": v(-0.8, -0.8, 0),
		"hand_r": v(0.09, -0.16, -0.14), "elbow_r": v(0.7, 0.2, -1), "aim_r": v(-0.1, 0.2, 1), "face_r": v(-0.3, 1, 0), "expression": &"shout",
	})
	var rear: RigPose = p(lead, {
		"hip": v(0.0, 0.515, 0.12), "hip_rot": v(11, -10, 0), "trunk": v(12, 36, 0), "step_r": v(22, -36, 0),
		"hand_r": v(-0.07, 0.03, 0.52), "aim_r": v(0, 0.03, 1), "face_r": v(-0.6, -1, 0), "elbow_r": v(0.8, -0.8, 0),
		"hand_l": v(-0.08, -0.16, -0.12), "elbow_l": v(-0.7, 0.2, -1), "aim_l": v(0.1, 0.2, 1), "face_l": v(0.3, 1, 0),
	})
	var lead_again: RigPose = p(lead, {"hip": v(-0.01, 0.52, 0.13), "hand_l": v(0.05, 0.07, 0.515)})
	# The last one is the one that bursts: everything goes with it.
	var last: RigPose = p(rear, {"hip": v(0.0, 0.49, 0.18), "hip_rot": v(15, 16, 0), "trunk": v(16, 34, 0), "step_r": v(32, -24, 0), "hand_l": v(-0.12, -0.12, -0.26)})
	var last_on: RigPose = p(last, {"hip": v(0.0, 0.50, 0.17), "expression": &"fierce"})
	c[&"fire_spark_volley"] = RigClip.move(&"fire_spark_volley").key(0, load_up).key(1, lead, HIT).key(1.0 + 5.0 / 18.0, rear, HIT) \
		.key(1.0 + 10.0 / 18.0, lead_again, HIT).key(1.0 + 15.0 / 18.0, last, HIT).key(2.2, last_on, FLOW).home(r, 0.62)
	for i: int in 4:
		c[&"fire_spark_volley"].event(1.0 + i * 5.0 / 18.0, &"spark_flash", {"bone": &"hand_l" if i % 2 == 0 else &"hand_r", "size": 1.0 if i < 3 else 1.6})


## Mobility, Flue Jump. Down on the haunches, both heels kick back at the
## floor, and the body goes out flat and long behind one foot.
static func _jump(c: Dictionary[StringName, RigClip], r: RigPose) -> void:
	var haunches: RigPose = p(r, {
		"hip": v(0, 0.50, -0.06), "hip_rot": v(26, -20, 0), "trunk": v(28, 0, 0), "look": v(-4, 0, 0),
		"foot_l": v(-0.12, 0, 0.18), "step_l": v(30, 0, 0), "foot_r": v(0.14, 0, -0.24), "step_r": v(40, -14, 0), "knee_r": v(0.3, 0, 1),
		"hand_l": v(-0.14, -0.28, -0.26), "hand_r": v(0.16, -0.26, -0.30), "elbow_l": v(-0.7, 0.4, -0.8), "elbow_r": v(0.7, 0.4, -0.8),
		"aim_l": v(0, 0, 0), "aim_r": v(0, 0, 0), "face_l": v(0, 0, 0), "face_r": v(0, 0, 0), "grip_l": &"fist", "expression": &"grit",
	})
	var off: RigPose = p(haunches, {
		"hip": v(0, 0.88, 0.0), "hip_rot": v(34, 0, 0), "trunk": v(16, 0, 0), "look": v(-6, 0, 0),
		"foot_l": v(-0.10, 0.34, -0.46), "step_l": v(66, 0, 0), "foot_r": v(0.11, 0.46, -0.56), "step_r": v(74, 0, 0), "knee_l": v(-0.1, -0.5, 1), "knee_r": v(0.1, -0.5, 1),
		"hand_l": v(-0.05, 0.02, 0.36), "elbow_l": v(-1, -0.6, 0), "hand_r": v(0.12, -0.20, 0.16), "elbow_r": v(1, -0.3, -0.5),
	})
	var tuck: RigPose = p(off, {
		"hip": v(0, 1.0, 0.0), "hip_rot": v(8, 16, 0), "trunk": v(20, 0, 0), "look": v(4, 0, 0),
		"foot_l": v(-0.10, 0.52, -0.22), "step_l": v(56, 0, 0), "knee_l": v(-0.2, 0, 1), "foot_r": v(0.09, 0.80, 0.18), "step_r": v(4, 0, 0), "knee_r": v(0.1, 0.9, 1),
		"hand_l": v(0.02, -0.04, 0.32), "hand_r": v(0.04, -0.12, 0.24),
	})
	# The flying line: heel, hip, crown and the trailing fists, all one spear.
	var spear: RigPose = p(tuck, {
		"hip": v(0, 1.0, 0.04), "hip_rot": v(-26, 34, 0), "trunk": v(4, -14, 0), "look": v(4, 0, 0),
		"foot_r": v(0.05, 1.06, 0.84), "step_r": v(-54, 0, 0), "knee_r": v(0, 1, 0.2), "foot_l": v(-0.08, 0.62, 0.06), "step_l": v(34, 0, 0), "knee_l": v(-0.3, 0.3, 1),
		"hand_l": v(-0.16, -0.20, -0.30), "elbow_l": v(-0.8, 0.1, -1), "hand_r": v(0.18, -0.22, 0.22), "elbow_r": v(1, -0.3, -0.6), "expression": &"shout",
	})
	var touch: RigPose = p(r, {
		"hip": v(0, 0.57, 0.0), "hip_rot": v(8, 24, 0), "trunk": v(14, -10, 0), "foot_r": v(0.11, 0, 0.44), "step_r": v(0, -4, 0), "knee_r": v(0.2, 0, 1),
		"foot_l": v(-0.12, 0.10, -0.38), "step_l": v(48, 8, 0), "knee_l": v(-0.2, 0, 1), "hand_l": v(-0.05, -0.18, 0.24), "hand_r": v(0.18, -0.26, -0.18), "grip_l": &"fist", "grip_r": &"fist",
	})
	# Written off the right leg and thrown off the left, so that it lands on
	# the front foot of the stance and the lunge punch grows out of it.
	tuck = tuck.mirrored()
	spear = spear.mirrored()
	touch = touch.mirrored()
	# It comes down exactly where the stance has it, so nothing shuffles after.
	touch.foot_l = r.foot_l
	touch.step_l = r.step_l
	# With no kick asked for, the same leap stays folded: knees up, over what
	# is on the floor, and the front leg reaches for the landing.
	var over: RigPose = p(tuck, {
		"hip": v(0, 0.98, 0.02), "hip_rot": v(16, 0, 0), "trunk": v(26, 0, 0), "look": v(-8, 0, 0),
		"foot_l": v(-0.10, 0.62, 0.20), "step_l": v(14, 0, 0), "foot_r": v(0.11, 0.56, -0.10), "step_r": v(48, 0, 0),
	})
	var reach: RigPose = p(touch, {
		"hip": v(0, 0.82, 0.0), "hip_rot": v(6, -14, 0), "trunk": v(18, 6, 0),
		"foot_l": v(-0.11, 0.26, 0.42), "step_l": v(-14, 0, 0), "foot_r": v(0.12, 0.34, -0.40), "step_r": v(60, -8, 0),
	})
	var plain: RigClip = RigClip.move(&"fire_flue_jump").key(0.5, haunches).key(1.12, off, FLOW).key(1.42, over, FLOW).key(1.78, reach, FLOW).key(2.8, touch, FLOW).home(r, 0.35).with_legs() \
		.event(1, &"flame_jet", {"bone": &"foot_l"}).event(1, &"flame_jet", {"bone": &"foot_r"}).event(1, &"dust", {"bone": &"hips", "size": 0.8})
	c[&"fire_flue_jump"] = plain
	c[&"dash"] = plain
	# The rules have the leg out from seven ticks into a flight of seventeen
	# until it lands. The picture says the same.
	c[&"fire_flue_jump:kick"] = RigClip.move(&"fire_flue_jump:kick").key(0.5, haunches).key(1.08, off, FLOW).key(1.24, tuck, FLOW).key(1.42, spear, FLOW).key(1.74, spear, FLOW).key(2.3, touch, FLOW).home(r, 0.45).with_legs() \
		.event(1, &"flame_jet", {"bone": &"foot_l"}).event(1, &"flame_jet", {"bone": &"foot_r"}).event(1, &"dust", {"bone": &"hips", "size": 0.8})


## Signature, Firing Day. A breath that opens the whole body like a flue,
## down, and up into a leap with two kicks in it: the first leg only lifts
## the second one higher. Lands in the drop stance and stays there while the
## fire goes over.
static func _signature(c: Dictionary[StringName, RigClip], r: RigPose) -> void:
	var breath: RigPose = p(r, {
		"hip": v(0.0, 0.84, -0.06), "hip_rot": v(-6, -20, 0), "trunk": v(-16, 10, 0), "look": v(-10, 0, 0),
		"foot_l": v(-0.14, 0, 0.26), "step_l": v(22, -2, 0), "foot_r": v(0.17, 0, -0.26), "step_r": v(20, -46, 0),
		"hand_l": v(-0.38, 0.20, 0.10), "aim_l": v(-0.7, 0.8, 0.1), "face_l": v(0.2, 0.3, 1), "elbow_l": v(-0.4, -1, -0.4), "grip_l": &"spread",
		"hand_r": v(0.38, 0.20, 0.04), "aim_r": v(0.7, 0.8, 0.1), "face_r": v(-0.2, 0.3, 1), "elbow_r": v(0.4, -1, -0.4), "grip_r": &"spread", "expression": &"calm",
	})
	var press: RigPose = p(r, {
		"hip": v(0.0, 0.46, -0.06), "hip_rot": v(22, -22, 0), "trunk": v(30, 6, 0), "look": v(2, 0, 0),
		"foot_l": v(-0.14, 0, 0.26), "step_l": v(10, -2, 0), "foot_r": v(0.17, 0, -0.26), "step_r": v(34, -40, 0),
		"hand_l": v(-0.14, -0.36, -0.20), "hand_r": v(0.14, -0.36, -0.22), "elbow_l": v(-1, 0.2, -0.5), "elbow_r": v(1, 0.2, -0.5),
		"aim_l": v(0, 0, 0), "aim_r": v(0, 0, 0), "face_l": v(0, 0, 0), "face_r": v(0, 0, 0), "grip_l": &"fist", "expression": &"grit",
	})
	var first: RigPose = p(press, {
		"hip": v(0.0, 1.06, 0.06), "hip_rot": v(-8, -20, 0), "trunk": v(2, 14, 0), "look": v(6, 0, 0),
		"foot_l": v(-0.07, 1.26, 0.72), "step_l": v(-24, 0, 0), "knee_l": v(-0.1, 1, 0.3), "foot_r": v(0.10, 0.36, -0.20), "step_r": v(60, -6, 0), "knee_r": v(0.2, 0.1, 1),
		"hand_l": v(-0.26, -0.02, 0.18), "hand_r": v(0.10, 0.20, 0.36), "elbow_l": v(-1, -0.2, -0.4), "elbow_r": v(1, -0.6, 0),
	})
	var second: RigPose = p(first, {
		"hip": v(0.0, 1.28, 0.10), "hip_rot": v(-24, 26, 0), "trunk": v(8, -16, 0), "look": v(12, 0, 0),
		"foot_r": v(0.03, 1.80, 0.66), "step_r": v(-30, 0, 0), "knee_r": v(0, 0.8, -0.3), "foot_l": v(-0.10, 0.62, -0.26), "step_l": v(66, 4, 0), "knee_l": v(-0.2, 0, 1),
		"hand_l": v(-0.06, 0.12, 0.44), "elbow_l": v(-1, -0.4, 0), "hand_r": v(0.30, -0.08, -0.30), "elbow_r": v(0.6, 0.3, -1), "expression": &"shout",
	})
	var hang: RigPose = p(second, {"hip": v(0.0, 1.24, 0.12), "hip_rot": v(-14, 14, 0), "trunk": v(12, -8, 0), "foot_r": v(0.05, 1.42, 0.80), "foot_l": v(-0.11, 0.58, -0.08), "step_l": v(46, 2, 0)})
	var fall: RigPose = p(drop(r), {
		"hip": v(0.03, 0.82, 0.0), "hip_rot": v(10, -30, 0), "trunk": v(20, 4, 0), "look": v(6, 0, 0),
		"foot_l": v(-0.13, 0.16, 0.44), "step_l": v(-10, -10, 0), "foot_r": v(0.18, 0.20, -0.04), "step_r": v(20, -40, 0), "knee_r": v(0.7, 0.2, 1),
		"hand_l": v(-0.10, 0.10, 0.40), "hand_r": v(0.30, 0.18, -0.20), "expression": &"grit",
	})
	var down: RigPose = p(drop(r), {"hip": v(0.04, 0.32, -0.18)})
	c[&"fire_firing_day"] = _day(&"fire_firing_day", [breath, press, first, second, hang, fall, down], 1.22, 1.45, 1.66).home(r, 0.6)
	# The stand-in signature every trade has until its own rules are written.
	# It is shorter, so the landing comes later in its beats.
	c[&"focus_burst"] = _day(&"focus_burst", [breath, press, first, second, hang, fall, down], 1.6, 2.1, 2.3).home(r, 0.6)


static func _day(named: StringName, poses: Array[RigPose], hang: float, fall: float, land: float) -> RigClip:
	var sat: RigPose = p(poses[6], {"hip": v(0.04, 0.345, -0.17), "trunk": v(21, 10, -8)})
	# The fire goes over, and the body draws what is left of it back in: a low
	# scoop round the front, up through the middle, and out into the stance.
	var scoop: RigPose = p(sat, {
		"hip": v(-0.02, 0.38, 0.02), "hip_rot": v(18, -20, 2), "trunk": v(30, 26, 4), "look": v(-8, -10, 0), "step_l": v(0, -8, 0), "step_r": v(26, -50, 0), "knee_l": v(-0.4, 0.3, 1),
		"hand_l": v(-0.36, -0.22, 0.10), "aim_l": v(-0.7, -0.2, 0.6), "face_l": v(0.2, -1, 0), "elbow_l": v(-0.7, 0.3, -0.8),
		"hand_r": v(0.04, -0.34, 0.34), "aim_r": v(-0.5, -0.1, 1), "face_r": v(-0.3, 1, 0.2), "elbow_r": v(1, -0.2, -0.3),
	})
	var draw_in: RigPose = p(scoop, {
		"hip": v(0.01, 0.50, -0.05), "hip_rot": v(8, -50, -2), "trunk": v(8, -8, -2), "look": v(2, 6, 0), "foot_l": v(-0.14, 0, 0.54), "foot_r": v(0.22, 0.05, -0.38), "step_r": v(16, -60, 0),
		"hand_l": v(0.10, -0.10, 0.24), "aim_l": v(0.4, 0.9, 0.2), "face_l": v(0, 0, -1), "elbow_l": v(-1, -0.6, 0),
		"hand_r": v(-0.10, -0.02, 0.28), "aim_r": v(-0.4, 0.9, 0.2), "face_r": v(0, 0, -1), "elbow_r": v(1, -0.6, 0), "grip_r": &"fist", "expression": &"calm",
	})
	return RigClip.move(named).key(0.18, poses[0]).key(0.52, poses[1], FLOW).key(0.8, poses[2], FLOW).key(1, poses[3], HIT).key(hang, poses[4], FLOW).key(fall, poses[5], FLOW) \
		.key(land, poses[6], HIT).key(lerpf(land, 2.36, 0.4), sat, FLOW).key(2.36, scoop, FLOW).key(2.68, draw_in, FLOW).with_legs() \
		.event(0.55, &"dust", {"bone": &"hips", "size": 0.8}).event(0.8, &"flame_jet", {"bone": &"foot_l"}).event(1, &"flame_cone", {"bone": &"foot_r"}) \
		.event(land, &"dust", {"bone": &"foot_r", "size": 0.8})
