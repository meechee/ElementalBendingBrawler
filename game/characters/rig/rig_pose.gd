class_name RigPose
extends RefCounted
## One pose of a fighter, described the way an animator would: where the
## hips are, how the trunk turns, where hands and feet go. RigSolver finds
## the joints. Nothing here can change the size or the length of any part of
## the body: a pose bends a fighter and never stretches one.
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
const FLOATS: Array[StringName] = [&"turn"]
## Fields that are only a direction. Their length says how strongly it is
## asked for: 1 is "exactly this way", 0 leaves it to the body, and anything
## between is on the way from one to the other.
const DIRECTIONS: Array[StringName] = [&"aim_l", &"aim_r", &"face_l", &"face_r", &"elbow_l", &"elbow_r", &"knee_l", &"knee_r"]

## A pose as one row of vectors, in the order of VECTORS, so that motion can
## be added, scaled and sprung without knowing what each number means.
enum {
	HIP, HIP_ROT, TRUNK, LOOK, HAND_L, HAND_R, AIM_L, AIM_R, FACE_L, FACE_R, ELBOW_L, ELBOW_R,
	FOOT_L, FOOT_R, STEP_L, STEP_R, KNEE_L, KNEE_R, TRAVEL,
	TURN,   ## turn, in x
	REACH,  ## how far each hand is from its shoulder: limbs swing on arcs
	ROW,    ## how many there are
}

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
## Drawing swaps.
var grip_l: StringName = &"loose"
var grip_r: StringName = &"loose"
var expression: StringName = &"calm"

var _row := PackedVector3Array()

## Length of thigh and shin together, the height of the ankle, how far each
## hip joint is from the middle, and from the ankle to the ball of the foot:
## the body every pose is written on.
const LEG: float = 0.806
const ANKLE: float = 0.085
const HIP_SIDE: float = 0.104
const BALL: float = 0.125


## A pose that starts as a copy of `base` with some fields changed.
static func make(changes: Dictionary, base: RigPose = null) -> RigPose:
	var p: RigPose = base.copy() if base != null else RigPose.new()
	for key: String in changes:
		if not (key in p):
			push_error("RigPose: unknown field %s" % key)
			continue
		var value: Variant = changes[key]
		p.set(key, (value as Vector3).normalized() if DIRECTIONS.has(StringName(key)) else value)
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


## The pose as a row (see the names above). An authored pose does not change
## once it is written, so its row is made once.
func row() -> PackedVector3Array:
	if _row.is_empty():
		_row = PackedVector3Array([
			hip, hip_rot, trunk, look, hand_l, hand_r, aim_l, aim_r, face_l, face_r, elbow_l, elbow_r,
			foot_l, foot_r, step_l, step_r, knee_l, knee_r, travel,
			Vector3(turn, 0.0, 0.0),
			Vector3(hand_l.length(), hand_r.length(), 0.0),
		])
	return _row


## Take every number from a row. The hands and the face are left alone.
func read(from: PackedVector3Array) -> void:
	hip = from[HIP]
	hip_rot = from[HIP_ROT]
	trunk = from[TRUNK]
	look = from[LOOK]
	hand_l = _on_arc(from[HAND_L], from[REACH].x)
	hand_r = _on_arc(from[HAND_R], from[REACH].y)
	aim_l = from[AIM_L]
	aim_r = from[AIM_R]
	face_l = from[FACE_L]
	face_r = from[FACE_R]
	elbow_l = from[ELBOW_L]
	elbow_r = from[ELBOW_R]
	foot_l = from[FOOT_L]
	foot_r = from[FOOT_R]
	step_l = from[STEP_L]
	step_r = from[STEP_R]
	knee_l = from[KNEE_L]
	knee_r = from[KNEE_R]
	travel = from[TRAVEL]
	turn = from[TURN].x
	_row = PackedVector3Array()


## A hand half way between two places is as far from its shoulder as half way
## between the two reaches, not on the straight line through the chest.
static func _on_arc(hand: Vector3, reach: float) -> Vector3:
	var far: float = hand.length()
	if far < 0.0001:
		return hand
	return hand * lerpf(1.0, reach / far, smoothstep(0.08, 0.24, far))


## The way an arm hangs in the air by itself, seen from the chest: a little
## to its own side, a little down and forwards. A hand that has to go right
## round comes past here, never through the shoulder or behind the back.
const EASY := Vector3(0.45, -0.30, 0.84)


## That direction for one arm, left 0 or right 1, for a row's chest.
static func easy(row_: PackedVector3Array, i: int) -> Vector3:
	return about(Vector3(-EASY.x if i == 0 else EASY.x, EASY.y, EASY.z), row_[HIP_ROT].y + row_[TRUNK].y)


## The direction half way between two hands, both seen from the shoulder.
static func half_way(a: Vector3, b: Vector3, by: Vector3) -> Vector3:
	var da: Vector3 = a.normalized()
	var db: Vector3 = b.normalized()
	# From one side to the other there are many ways round. The further apart
	# the two are, the more the arm chooses the easy one.
	var apart: float = smoothstep(0.35, 0.98, -da.dot(db))
	var mid: Vector3 = da + db + by.normalized() * apart
	return mid.normalized() if mid.length_squared() > 0.0001 else by.normalized()


## A hand part of the way from `a` to `b`, by way of `mid` (half_way). It
## swings round the shoulder. Straight across, it would come close to the
## shoulder, and an arm that is out at its length turns round there in a
## single tick.
static func swing(a: Vector3, b: Vector3, mid: Vector3, t: float) -> Vector3:
	var la: float = a.length()
	var lb: float = b.length()
	if la < 0.02 or lb < 0.02:
		return a.lerp(b, t)
	var way: Vector3 = _slide(_slide(a / la, mid, t), _slide(mid, b / lb, t), t)
	return way * lerpf(la, lb, t)


## From one direction to another at an even pace.
static func _slide(a: Vector3, b: Vector3, t: float) -> Vector3:
	var angle: float = acos(clampf(a.dot(b), -1.0, 1.0))
	if angle < 0.001 or angle > 3.14:
		return a.lerp(b, t).normalized()
	return (a * sin((1.0 - t) * angle) + b * sin(t * angle)) / sin(angle)


## The same for a body that spins under the arm: from `a` to `b` while the
## chest goes round by `spin` degrees, and `mid` is seen from the first chest.
static func swing_round(a: Vector3, b: Vector3, mid: Vector3, spin: float, t: float) -> Vector3:
	if absf(spin) < 0.01:
		return swing(a, b, mid, t)
	return about(swing(a, about(b, -spin), mid, t), spin * t)


## Turned to the left by so many degrees.
static func about(v: Vector3, degrees: float) -> Vector3:
	var turned: float = deg_to_rad(degrees)
	return Vector3(v.x * cos(turned) - v.z * sin(turned), v.y, v.x * sin(turned) + v.z * cos(turned))


## The turn that takes one hand to where another one is, by way of `mid`: its
## axis, as long as the angle in radians.
static func swung(a: Vector3, b: Vector3, mid: Vector3) -> Vector3:
	if a.length() < 0.02 or b.length() < 0.02:
		return Vector3.ZERO
	var q: Quaternion = Quaternion(mid, b.normalized()) * Quaternion(a.normalized(), mid)
	var axis := Vector3(q.x, q.y, q.z)
	var most: float = axis.length()
	return axis / most * 2.0 * atan2(most, q.w) if most > 0.00001 else Vector3.ZERO


## A hand after such a turn.
static func turned_by(hand: Vector3, turn_: Vector3) -> Vector3:
	var angle: float = turn_.length()
	return hand.rotated(turn_ / angle, angle) if angle > 0.00001 else hand


## Part of the way from one pose to another. The hands' drawings and the face
## are those of the nearer one.
static func mix(a: RigPose, b: RigPose, t: float) -> RigPose:
	var p: RigPose = (b if t > 0.5 else a).copy()
	var ra: PackedVector3Array = a.row()
	var rb: PackedVector3Array = b.row()
	var out := PackedVector3Array()
	out.resize(ROW)
	for i: int in ROW:
		out[i] = ra[i].lerp(rb[i], t)
	for i: int in 2:
		out[HAND_L + i] = swing(ra[HAND_L + i], rb[HAND_L + i], half_way(ra[HAND_L + i], rb[HAND_L + i], easy(out, i)), t)
	p.read(out)
	return p


## Metres the hips have to sink for both legs to reach the feet that are on
## the floor. A foot in the air counts for less the higher it is.
static func sinks(row_: PackedVector3Array) -> float:
	return maxf(0.0, maxf(short(row_, 0), short(row_, 1)))


## Where a leg hangs from, in x and z: left 0 or right 1.
static func leg_top(row_: PackedVector3Array, i: int) -> Vector2:
	var turned: float = deg_to_rad(row_[HIP_ROT].y)
	var side: float = -HIP_SIDE if i == 0 else HIP_SIDE
	# In authoring space forward is z, and turning left takes the right hip forward.
	return Vector2(row_[HIP].x + side * cos(turned), row_[HIP].z + side * sin(turned))


## The same for one leg, left 0 or right 1. Below nought it has that much to
## spare.
static func short(row_: PackedVector3Array, i: int) -> float:
	var hip_: Vector3 = row_[HIP]
	var foot: Vector3 = row_[FOOT_L + i]
	var down: float = 1.0 - smoothstep(0.03, 0.16, foot.y)
	if down <= 0.0:
		return 0.0
	var joint: Vector2 = leg_top(row_, i)
	var heel: float = deg_to_rad(clampf(row_[STEP_L + i].x, 0.0, 70.0))
	# A raised heel brings the ankle up and forward over the ball.
	var ankle := Vector2(foot.x, foot.z + BALL * (1.0 - cos(heel)) + ANKLE * sin(heel) * 0.5)
	var far: float = minf(joint.distance_to(ankle), LEG * 0.94)
	var most: float = foot.y + ANKLE + BALL * sin(heel) + sqrt(LEG * LEG - far * far)
	return (hip_.y - most) * down


## How far out from under the hip a foot can be on the floor with its heel
## raised by so many degrees, for hips at a height.
static func reach_out(hips: float, heel: float) -> float:
	var up: float = hips - ANKLE - BALL * sin(deg_to_rad(clampf(heel, 0.0, 70.0)))
	return sqrt(maxf(0.02, LEG * LEG - up * up))


## The other way round: how many degrees the heel has to come up for a foot
## that is so far out.
static func heel_at(hips: float, far: float) -> float:
	var up: float = hips - ANKLE - sqrt(maxf(0.0, LEG * LEG - far * far))
	return rad_to_deg(asin(clampf(up / BALL, 0.0, 0.94)))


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
	p.grip_l = grip_r
	p.grip_r = grip_l
	return p
