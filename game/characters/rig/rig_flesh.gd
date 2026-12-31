class_name RigFlesh
extends RefCounted
## The bones of a generated body that RigSolver knows nothing about: fingers,
## which close and open over a few ticks as a grip changes, and the helpers
## that keep a folded limb round. A helper stands between two joints and turns
## part of the way from one to the other, so the skin over an elbow is never
## shared by two bones that point in different directions.

## How far every finger is bent in each grip, in degrees: [first joint, second,
## last, away from the middle finger towards the thumb], for the index, the
## middle, the ring and the little finger.
const GRIPS: Dictionary[StringName, Array] = {
	&"loose": [[20, 26, 12, 3], [26, 32, 16, 0], [32, 36, 18, -3], [38, 38, 20, -7]],
	&"palm": [[3, 4, 2, 2], [2, 4, 2, 0], [3, 4, 2, -2], [5, 6, 3, -5]],
	&"spread": [[2, 8, 4, 14], [0, 8, 4, 2], [3, 9, 5, -11], [6, 11, 6, -23]],
	&"fist": [[82, 98, 58, 2], [86, 102, 62, 0], [88, 102, 62, -2], [90, 100, 60, -4]],
	&"claw": [[6, 52, 40, 12], [4, 56, 44, 1], [8, 56, 44, -10], [12, 54, 42, -20]],
}
## Where the three bones of the thumb point. A thumb has no plane of its own
## to bend in, so these are directions: x across the hand, away from the
## thumb; y back towards the wrist; z out of the back of the hand.
const THUMBS: Dictionary[StringName, Array] = {
	&"loose": [Vector3(-0.55, -0.70, -0.45), Vector3(-0.20, -0.90, -0.40), Vector3(-0.05, -0.95, -0.32)],
	&"palm": [Vector3(-0.62, -0.62, -0.48), Vector3(-0.22, -0.93, -0.28), Vector3(0.05, -0.97, -0.22)],
	&"spread": [Vector3(-0.85, -0.42, -0.30), Vector3(-0.72, -0.68, -0.15), Vector3(-0.62, -0.78, -0.05)],
	&"fist": [Vector3(-0.36, -0.72, -0.60), Vector3(0.30, -0.94, -0.14), Vector3(0.96, -0.26, 0.06)],
	&"claw": [Vector3(-0.65, -0.45, -0.62), Vector3(-0.30, -0.70, -0.65), Vector3(0.15, -0.72, -0.68)],
}
## Ticks for a hand to get half way to its next grip.
const CLOSE: float = 1.5
const _NUMBERS: int = 16 + 9

var _model: RigModel
var _fingers: Array[Dictionary] = []
var _now: Array[PackedFloat32Array] = []
var _was: Array[PackedFloat32Array] = []


func _init(model: RigModel) -> void:
	_model = model
	_fingers = model.fingers
	for side: int in 2:
		_now.append(_flat(&"loose"))
		_was.append(_flat(&"loose"))


static func _flat(grip: StringName) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for finger: Array in GRIPS.get(grip, GRIPS[&"loose"]):
		for number: Variant in finger:
			out.append(float(number))
	for way: Vector3 in THUMBS.get(grip, THUMBS[&"loose"]):
		out.append_array([way.x, way.y, way.z])
	return out


## One tick: the fingers go on towards the grips the pose asks for.
func step(grip_l: StringName, grip_r: StringName, at_once: bool = false) -> void:
	for side: int in 2:
		var want: PackedFloat32Array = _flat(grip_l if side == 0 else grip_r)
		_was[side] = _now[side]
		var next: PackedFloat32Array = _now[side].duplicate()
		var share: float = 1.0 if at_once else 1.0 - pow(0.5, 1.0 / CLOSE)
		for i: int in _NUMBERS:
			next[i] = lerpf(next[i], want[i], share)
		_now[side] = next
		if at_once:
			_was[side] = next


## Place every finger and helper, `part` of the way from the last tick to
## this one. `bones` already holds the 21 joints.
func place(bones: Array[Transform3D], rest: PackedVector3Array, part: float) -> void:
	for f: Dictionary in _fingers:
		var bone: int = f["bone"]
		var joint: int = f["joint"]
		var side: int = 0 if _model.bone_names[f["hand"]] == "hand_l" else 1
		var parent: int = _model.bone_parents[bone]
		var from: Transform3D = bones[parent]
		if int(f["finger"]) == 0:
			var way: Vector3 = _thumb(_was[side], joint).lerp(_thumb(_now[side], joint), part)
			if side == 1:
				way.x = -way.x
			var hand: Basis = bones[f["hand"]].basis * (_model.turns[f["hand"]] as Basis)
			var swing := Quaternion((from.basis * (f["along"] as Vector3)).normalized(), (hand * way).normalized())
			bones[bone] = Transform3D(Basis(swing) * from.basis, from * (rest[bone] - rest[parent]))
			continue
		var at: int = (int(f["finger"]) - 1) * 4
		var bent: float = lerpf(_was[side][at + joint], _now[side][at + joint], part) - float(f["rest"])
		var turn := Quaternion(f["curl"], deg_to_rad(bent))
		if joint == 0:
			var fanned: float = lerpf(_was[side][at + 3], _now[side][at + 3], part) - float(f["fanned"])
			turn = Quaternion(f["fan"], deg_to_rad(fanned)) * turn
		bones[bone] = Transform3D(from.basis * Basis(turn), from * (rest[bone] - rest[parent]))
	for h: Dictionary in _model.helpers:
		_help(h, bones, rest)


static func _thumb(numbers: PackedFloat32Array, joint: int) -> Vector3:
	var at: int = 16 + joint * 3
	return Vector3(numbers[at], numbers[at + 1], numbers[at + 2])


func _help(h: Dictionary, bones: Array[Transform3D], rest: PackedVector3Array) -> void:
	var a: Quaternion = bones[h["a"]].basis.get_rotation_quaternion()
	var b: Quaternion = bones[h["b"]].basis.get_rotation_quaternion()
	var bone: int = h["bone"]
	var share: float = h["share"]
	var where: Vector3 = bones[h["b"]].origin
	var q: Quaternion
	match h["kind"]:
		&"half":
			q = a.slerp(b, share)
		&"swing":
			# Bend with the limb but do not twist with it.
			var along: Vector3 = _along(h["b"], rest)
			var turn: Quaternion = a.inverse() * b
			q = a * Quaternion.IDENTITY.slerp(turn * _twist(turn, along).inverse(), share)
		&"twist":
			# Turn with the hand and stay in line with the forearm.
			var along: Vector3 = (rest[h["b"]] - rest[h["a"]]).normalized()
			q = a * Quaternion.IDENTITY.slerp(_twist(a.inverse() * b, along), share)
			where = bones[h["a"]] * (rest[bone] - rest[h["a"]])
	bones[bone] = Transform3D(Basis(q), where)


## The way a limb runs from this joint at rest.
func _along(joint: int, rest: PackedVector3Array) -> Vector3:
	var next: int = _model.bone(String(_model.bone_names[joint]).replace("arm_", "fore_").replace("thigh_", "shin_"))
	return (rest[next] - rest[joint]).normalized()


## The part of a turn that goes round `axis`.
static func _twist(turn: Quaternion, axis: Vector3) -> Quaternion:
	var on: Vector3 = axis * axis.dot(Vector3(turn.x, turn.y, turn.z))
	var t := Quaternion(on.x, on.y, on.z, turn.w)
	return t.normalized() if t.length_squared() > 0.000001 else Quaternion.IDENTITY
