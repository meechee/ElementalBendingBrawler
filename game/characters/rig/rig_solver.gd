class_name RigSolver
extends RefCounted
## From a pose to joints. It knows a person's joints and how long the bones
## between them are, and nothing about what the body is made of: no meshes,
## no materials, no cloth. Whatever draws the fighter gives it the rest
## positions of these 21 joints and gets back, for each of them, where the
## joint is and how far it has turned from rest. That is all a body has to
## understand, so one can be swapped for another without touching a single
## move (see docs/FIGHTER_BODIES.md).

enum {
	HIPS, SPINE, CHEST, NECK, HEAD,
	CLAV_L, ARM_L, FORE_L, HAND_L, THIGH_L, SHIN_L, FOOT_L, TOE_L,
	CLAV_R, ARM_R, FORE_R, HAND_R, THIGH_R, SHIN_R, FOOT_R, TOE_R,
	JOINTS,
}
const NAMES: Array[StringName] = [
	&"hips", &"spine", &"chest", &"neck", &"head",
	&"clav_l", &"arm_l", &"fore_l", &"hand_l", &"thigh_l", &"shin_l", &"foot_l", &"toe_l",
	&"clav_r", &"arm_r", &"fore_r", &"hand_r", &"thigh_r", &"shin_r", &"foot_r", &"toe_r",
]
## The joint each one hangs from.
const PARENTS: Array[int] = [
	-1, HIPS, SPINE, CHEST, NECK,
	CHEST, CLAV_L, ARM_L, FORE_L, HIPS, THIGH_L, SHIN_L, FOOT_L,
	CHEST, CLAV_R, ARM_R, FORE_R, HIPS, THIGH_R, SHIN_R, FOOT_R,
]
## The body the poses were written on: arm from shoulder to wrist, and the
## height of the hip joints.
const ARM: float = 0.51
const HIP_HEIGHT: float = 0.90

## Rest positions, model space, facing -Z.
var rest := PackedVector3Array()
## This pose: origin is where the joint is, basis how it has turned.
var at: Array[Transform3D] = []

var _upper: float
var _fore: float
var _thigh: float
var _shin: float
## This body's size against the one the poses were written on.
var _arm_scale: float = 1.0
var _leg_scale: float = 1.0


func _init(rests: PackedVector3Array) -> void:
	rest = rests
	at.resize(JOINTS)
	for i: int in JOINTS:
		at[i] = Transform3D(Basis.IDENTITY, rest[i])
	_upper = rest[ARM_R].distance_to(rest[FORE_R])
	_fore = rest[FORE_R].distance_to(rest[HAND_R])
	_thigh = rest[THIGH_R].distance_to(rest[SHIN_R])
	_shin = rest[SHIN_R].distance_to(rest[FOOT_R])
	_arm_scale = (_upper + _fore) / ARM
	_leg_scale = rest[THIGH_R].y / HIP_HEIGHT


## Poses are written with forward as +Z.
static func flip(v: Vector3) -> Vector3:
	return Vector3(v.x, v.y, -v.z)


static func turned(deg: Vector3) -> Basis:
	return Basis.from_euler(Vector3(deg_to_rad(-deg.x), deg_to_rad(deg.y), deg_to_rad(-deg.z)), EULER_ORDER_YXZ)


## The axes that have Y along `dir` and X towards `side`.
static func frame(dir: Vector3, side: Vector3) -> Basis:
	var y: Vector3 = dir.normalized()
	var x: Vector3 = side - y * side.dot(y)
	if x.length_squared() < 0.0001:
		x = Vector3.RIGHT - y * y.x if absf(y.x) < 0.9 else Vector3.BACK - y * y.z
	x = x.normalized()
	return Basis(x, y, x.cross(y))


## The rotation that carries one direction and side onto another.
static func carry(rest_dir: Vector3, rest_side: Vector3, dir: Vector3, side: Vector3) -> Basis:
	return frame(dir, side) * frame(rest_dir, rest_side).inverse()


func solve(p: RigPose) -> void:
	var whole := Basis(Vector3.UP, deg_to_rad(p.turn))
	var hip_b: Basis = whole * turned(p.hip_rot)
	at[HIPS] = Transform3D(hip_b, whole * flip(p.hip) * _leg_scale + Vector3(0, rest[HIPS].y - rest[THIGH_R].y, 0))
	at[SPINE] = Transform3D(hip_b * turned(p.trunk * 0.35), at[HIPS] * (rest[SPINE] - rest[HIPS]))
	at[CHEST] = Transform3D(hip_b * turned(p.trunk * 0.75), at[SPINE] * (rest[CHEST] - rest[SPINE]))
	var chest_b: Basis = hip_b * turned(p.trunk)
	at[CHEST].basis = chest_b
	var head_b: Basis = whole * turned(p.look)
	var neck_b := Basis(chest_b.get_rotation_quaternion().slerp(head_b.get_rotation_quaternion(), 0.4))
	at[NECK] = Transform3D(neck_b, at[CHEST] * (rest[NECK] - rest[CHEST]))
	at[HEAD] = Transform3D(head_b, at[NECK] * (rest[HEAD] - rest[NECK]))
	_arm(CLAV_L, -1.0, whole, p.hand_l, p.elbow_l, p.aim_l, p.face_l)
	_arm(CLAV_R, 1.0, whole, p.hand_r, p.elbow_r, p.aim_r, p.face_r)
	_leg(THIGH_L, whole, p.foot_l, p.step_l, p.knee_l, p.hip_rot)
	_leg(THIGH_R, whole, p.foot_r, p.step_r, p.knee_r, p.hip_rot)


func _arm(clav: int, sx: float, whole: Basis, reach: Vector3, elbow: Vector3, aim: Vector3, palm: Vector3) -> void:
	var arm: int = clav + 1
	var fore: int = clav + 2
	var hand: int = clav + 3
	var chest: Transform3D = at[CHEST]
	var offset: Vector3 = whole * flip(reach) * _arm_scale
	# The shoulder girdle follows a hand that reaches up, across or forward.
	var clav_at: Vector3 = chest * (rest[clav] - rest[CHEST])
	var socket: Vector3 = chest.basis * (rest[arm] - rest[clav])
	var pull: Vector3 = offset / (_upper + _fore)
	var out: Vector3 = chest.basis.x * sx
	pull -= out * pull.dot(out) * 0.6
	pull += chest.basis.y * 0.35
	var shifted: Vector3 = (socket + pull.limit_length(1.0) * 0.052).normalized() * socket.length()
	at[clav] = Transform3D(Basis(Quaternion(socket.normalized(), shifted.normalized())) * chest.basis, clav_at)
	var shoulder: Vector3 = clav_at + shifted
	var target: Vector3 = shoulder + offset
	var most: float = (_upper + _fore) * 0.999
	if offset.length() > most:
		target = shoulder + offset.normalized() * most
	var side: Vector3 = whole * flip(elbow)
	var joint: Vector3 = bend(shoulder, target, side, _upper, _fore)
	var up_dir: Vector3 = (joint - shoulder).normalized()
	var fo_dir: Vector3 = (target - joint).normalized()
	at[arm] = Transform3D(carry((rest[fore] - rest[arm]).normalized(), Vector3.BACK, up_dir, side), shoulder)
	at[fore] = Transform3D(carry((rest[hand] - rest[fore]).normalized(), Vector3.BACK, fo_dir, side), joint)
	# Hand space: fingers along -Y, palm towards -Z. A direction shorter than
	# 1 is only partly asked for; the rest is what the forearm would do.
	var asked: float = minf(aim.length(), 1.0)
	var fingers: Vector3 = fo_dir * (1.0 - asked) + whole * flip(aim)
	var meant: float = minf(palm.length(), 1.0)
	var facing: Vector3 = (-chest.basis.x * sx + chest.basis.z * 0.35).normalized() * (1.0 - meant) + whole * flip(palm)
	var hy: Vector3 = -fingers.normalized() if fingers.length_squared() > 0.0001 else -fo_dir
	var hz: Vector3 = -facing
	hz -= hy * hz.dot(hy)
	if hz.length_squared() < 0.0004:
		hz = chest.basis.z - hy * chest.basis.z.dot(hy)
	hz = hz.normalized()
	at[hand] = Transform3D(Basis(hy.cross(hz), hy, hz), target)


func _leg(thigh: int, whole: Basis, spot: Vector3, step: Vector3, knee: Vector3, hip_rot: Vector3) -> void:
	var shin: int = thigh + 1
	var foot: int = thigh + 2
	var toe: int = thigh + 3
	var hips: Transform3D = at[HIPS]
	var top: Vector3 = hips * (rest[thigh] - rest[HIPS])
	# Lifting the heel turns the foot around the ball, not the ankle.
	var yaw := Basis(Vector3.UP, deg_to_rad(step.y))
	var foot_b: Basis = whole * yaw * Basis(Vector3.RIGHT, deg_to_rad(-step.x)) * Basis(Vector3.BACK, deg_to_rad(-step.z))
	var ankle_up := Vector3(0, rest[foot].y, 0.0)
	var ball := Vector3(0, 0, -0.125) * _leg_scale
	var floor_at: Vector3 = whole * flip(spot) * _leg_scale
	var pivot: Vector3 = floor_at + whole * yaw * ball
	var ankle: Vector3 = pivot + foot_b * (ankle_up - ball)
	var side: Vector3 = whole * flip(knee_way(step.y, hip_rot, knee))
	var most: float = (_thigh + _shin) * 0.999
	if top.distance_to(ankle) > most:
		ankle = top + (ankle - top).normalized() * most
	var joint: Vector3 = bend(top, ankle, side, _thigh, _shin)
	at[thigh] = Transform3D(carry((rest[shin] - rest[thigh]).normalized(), Vector3.FORWARD, (joint - top).normalized(), side), top)
	at[shin] = Transform3D(carry((rest[foot] - rest[shin]).normalized(), Vector3.FORWARD, (ankle - joint).normalized(), side), joint)
	at[foot] = Transform3D(foot_b, ankle)
	# Toes stay flat on the floor while the heel is up.
	var flat: float = clampf((0.05 - spot.y) / 0.04, 0.0, 1.0) if step.x > 0.0 else 0.0
	var toe_b: Basis = whole * yaw * Basis(Vector3.RIGHT, deg_to_rad(-step.x * lerpf(1.0, 0.25, flat)))
	at[toe] = Transform3D(toe_b if step.x > 0.0 else foot_b, Transform3D(foot_b, ankle) * (rest[toe] - rest[foot]))


## Which way a knee points in a pose: over the toes and a little to the
## front, as far as the pose does not say otherwise.
static func knee_way(toes: float, hip_rot: Vector3, knee: Vector3) -> Vector3:
	var asked: float = minf(knee.length(), 1.0)
	var ahead: Vector3 = Basis(Vector3.UP, deg_to_rad(_knee_yaw(toes))) * Vector3.FORWARD + turned(hip_rot) * Vector3.FORWARD * 0.35
	return flip(ahead.normalized()) * (1.0 - asked) + knee


## The knee goes over the toes as far as a knee can. Further round than that
## it comes back to the front, so that a foot passing through dead behind does
## not throw it from one side to the other.
static func _knee_yaw(toes: float) -> float:
	var off: float = wrapf(toes, -180.0, 180.0)
	return signf(off) * (absf(off) if absf(off) < 80.0 else (180.0 - absf(off)) * 0.8)


## Where the middle joint of a two-part limb goes.
static func bend(root: Vector3, tip: Vector3, side: Vector3, a: float, b: float) -> Vector3:
	var to: Vector3 = tip - root
	var d: float = clampf(to.length(), absf(a - b) + 0.02, (a + b) * 0.999)
	var dir: Vector3 = to.normalized() if to.length_squared() > 0.000001 else Vector3.DOWN
	var x: float = (a * a - b * b + d * d) / (2.0 * d)
	var h: float = sqrt(maxf(0.0, a * a - x * x))
	var s: Vector3 = side - dir * side.dot(dir)
	if s.length_squared() < 0.0001:
		s = Vector3.BACK - dir * dir.z
	return root + dir * x + s.normalized() * h
