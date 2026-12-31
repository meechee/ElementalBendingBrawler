class_name RigPose
extends RefCounted
## One held drawing of a fighter, described the way an animator would:
## where the hips are, how the trunk turns, where hands and feet go. The rig
## solves the joints.
##
## Authoring space: x is the fighter's right, y is up, z is FORWARD, in
## metres (the rig flips z for Godot). Hands are measured from their own
## shoulder, so a straight punch is (0, 0, 0.5) however low the stance is.
## Feet are measured on the floor from the fighter's centre.
## Angles are degrees: x leans forward, y turns left, z tips right.

const VECTORS: Array[StringName] = [
	&"hip", &"hip_rot", &"trunk", &"look", &"hand_l", &"hand_r", &"aim_l", &"aim_r", &"face_l", &"face_r",
	&"elbow_l", &"elbow_r", &"foot_l", &"foot_r", &"step_l", &"step_r", &"knee_l", &"knee_r", &"travel",
]
const FLOATS: Array[StringName] = [&"turn", &"stretch_l", &"stretch_r", &"stretch_leg_l", &"stretch_leg_r", &"squash", &"size_l", &"size_r"]

## Hip centre, and its height above the floor.
var hip := Vector3(0, 0.90, 0)
var hip_rot := Vector3.ZERO
## Bend and twist of the chest on top of the hips.
var trunk := Vector3.ZERO
## Where the head points, measured from the fighter's front, not the chest.
var look := Vector3.ZERO
var hand_l := Vector3(-0.10, -0.45, 0.10)
var hand_r := Vector3(0.10, -0.45, 0.10)
## Which way the fingers point and which way the palm faces. Zero = natural.
var aim_l := Vector3.ZERO
var aim_r := Vector3.ZERO
var face_l := Vector3.ZERO
var face_r := Vector3.ZERO
## Which way each elbow points.
var elbow_l := Vector3(-0.5, -0.8, -0.5)
var elbow_r := Vector3(0.5, -0.8, -0.5)
var foot_l := Vector3(-0.13, 0, 0)
var foot_r := Vector3(0.13, 0, 0)
## Foot angles: x lifts the heel, y turns the toes left, z rolls.
var step_l := Vector3(0, 14, 0)
var step_r := Vector3(0, -14, 0)
## Which way each knee points. Zero = over the toes.
var knee_l := Vector3.ZERO
var knee_r := Vector3.ZERO
## Whole-body turn in degrees, and movement across the floor. The match
## moves the fighter itself, so only the move viewer uses `travel`.
var turn: float = 0.0
var travel := Vector3.ZERO
## Smear: how much longer than life a limb is drawn on this drawing.
var stretch_l: float = 1.0
var stretch_r: float = 1.0
var stretch_leg_l: float = 1.0
var stretch_leg_r: float = 1.0
## Under 1 the whole body is pressed down and wide, over 1 drawn up tall.
var squash: float = 1.0
## How large each hand is drawn. A strike grows as it nears the eye.
var size_l: float = 1.0
var size_r: float = 1.0
## Drawing swaps.
var grip_l: StringName = &"loose"
var grip_r: StringName = &"loose"
var expression: StringName = &"calm"


## A pose that starts as a copy of `base` with some fields changed.
static func make(changes: Dictionary, base: RigPose = null) -> RigPose:
	var p: RigPose = base.copy() if base != null else RigPose.new()
	for key: String in changes:
		if not (key in p):
			push_error("RigPose: unknown field %s" % key)
			continue
		p.set(key, changes[key])
	return p


func copy() -> RigPose:
	var p := RigPose.new()
	for f: StringName in VECTORS:
		p.set(f, get(f))
	for f: StringName in FLOATS:
		p.set(f, get(f))
	p.grip_l = grip_l
	p.grip_r = grip_r
	p.expression = expression
	return p


## The same pose seen in a mirror.
func mirrored() -> RigPose:
	var p: RigPose = copy()
	for pair: Array in [[&"hand_l", &"hand_r"], [&"aim_l", &"aim_r"], [&"face_l", &"face_r"], [&"elbow_l", &"elbow_r"],
			[&"foot_l", &"foot_r"], [&"knee_l", &"knee_r"]]:
		p.set(pair[0], (get(pair[1]) as Vector3) * Vector3(-1, 1, 1))
		p.set(pair[1], (get(pair[0]) as Vector3) * Vector3(-1, 1, 1))
	p.step_l = step_r * Vector3(1, -1, -1)
	p.step_r = step_l * Vector3(1, -1, -1)
	p.hip = hip * Vector3(-1, 1, 1)
	p.travel = travel * Vector3(-1, 1, 1)
	for f: StringName in [&"hip_rot", &"trunk", &"look"]:
		p.set(f, (get(f) as Vector3) * Vector3(1, -1, -1))
	p.turn = -turn
	p.stretch_l = stretch_r
	p.stretch_r = stretch_l
	p.stretch_leg_l = stretch_leg_r
	p.stretch_leg_r = stretch_leg_l
	p.size_l = size_r
	p.size_r = size_l
	p.grip_l = grip_r
	p.grip_r = grip_l
	return p


## An in-between drawing. Hands and feet travel on arcs, because limbs do.
static func between(a: RigPose, b: RigPose, t: float) -> RigPose:
	if t <= 0.0:
		return a
	if t >= 1.0:
		return b
	var p: RigPose = (a if t < 0.5 else b).copy()
	for f: StringName in VECTORS:
		var va: Vector3 = a.get(f)
		var vb: Vector3 = b.get(f)
		var v: Vector3 = va.lerp(vb, t)
		if f == &"hand_l" or f == &"hand_r":
			var length: float = lerpf(va.length(), vb.length(), t)
			if v.length() > 0.05:
				v = v.normalized() * length
		elif String(f).begins_with("aim") or String(f).begins_with("face") or String(f).begins_with("knee"):
			# Zero means "natural", which cannot be blended with a direction.
			if va == Vector3.ZERO or vb == Vector3.ZERO:
				v = va if t < 0.5 else vb
		p.set(f, v)
	for f: StringName in FLOATS:
		p.set(f, lerpf(a.get(f), b.get(f), t))
	return p
