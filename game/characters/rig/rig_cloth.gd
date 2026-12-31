class_name RigCloth
extends RefCounted
## Everything on a body that swings: skirt panels, sash ends, hair. Each is
## made of strands of bones hung from a joint. A strand keeps its length,
## feels the body speed up, stop and turn, stays outside the legs or the
## trunk, and leans back towards the shape it was modelled in.
##
## swing() once a tick, hang() once a frame.

## How far a cloth may gather between two strands, and how far it may give.
const GATHER: float = 0.80
const GIVE: float = 1.05
## The sharpest bend from one bone of a strand to the next, on top of the one
## it was modelled with, as a cosine and the sine that goes with it. Cloth
## rolls over a knee, it does not fold like a ruler, and a ponytail does not
## roll itself into a bun. The first bone of a ponytail is held by its tie.
const BEND := Vector2(0.80, 0.60)
const BEND_HAIR := Vector2(0.92, 0.392)
const BEND_TIE := Vector2(0.77, 0.638)
## How steeply a bone of a strand may point up, as a sine, measured along
## the body it hangs from: the tail of the hair streams out behind and never
## stands on end, short locks hang, the back of a skirt never flies up behind
## the shoulders though its hem may flick, the front of it goes up with a
## knee. And how far hair may point to the front: it stays out of the face.
const RISE_TAIL: float = 0.12
const RISE_LOCK: float = -0.25
const RISE_FRONT: float = 0.30
const RISE_BACK := Vector2(-0.55, -0.05)
const FRONT_TAIL: float = 0.22
const FRONT_LOCK: float = 0.50
const LONG_HAIR: float = 0.20
## ...and how much steeper for each metre a second of a real fall.
const RISE_FALLING: float = 0.04
## Speed kept from one tick to the next: lower hangs heavier.
const DRAG: float = 0.925
const DRAG_SETTLING: float = 0.70
const SETTLES: int = 12
const FALL := Vector3(0, -24.0, 0)
## The share of its modelled stiffness a strand springs back with each tick.
const STIFF: float = 0.28
## How much of the way its joint goes a strand is simply taken along. Hips
## that sink half a metre in a tenth of a second would leave hair and cloth
## standing in the air; what is left over is the swing.
const CARRY := Vector3(0.45, 0.80, 0.45)
## How much of the body's own speeding up, stopping and turning the cloth
## feels, how hard moving air pushes it back, and the most push there is.
const WEIGHT: float = 0.42
const AIR: float = 3.4
const PUSH_MOST: float = 40.0
const TRAIL: float = 0.55
## A little air is always moving, or a fighter who waits looks frozen.
const BREEZE: float = 0.85
## What is under the cloth: joint, joint, the entry in RigModel.sizes, and
## the thickness at both ends for a model that has none.
const LEGS: Array[Array] = [
	[&"thigh_l", &"shin_l", &"thigh", 0.128, 0.128], [&"thigh_r", &"shin_r", &"thigh", 0.128, 0.128],
	[&"shin_l", &"foot_l", &"shin", 0.105, 0.105], [&"shin_r", &"foot_r", &"shin", 0.105, 0.105],
	[&"thigh_l", &"thigh_r", &"pelvis", 0.115, 0.115],
]
const TRUNK: Array[Array] = [
	[&"spine", &"neck", &"trunk", 0.125, 0.125], [&"arm_l", &"arm_r", &"", 0.085, 0.085], [&"neck", &"head", &"", 0.075, 0.075],
	[&"arm_l", &"fore_l", &"upper_arm", 0.06, 0.05], [&"arm_r", &"fore_r", &"upper_arm", 0.06, 0.05],
]

var _model: RigModel
var _rest: PackedVector3Array
## One entry a strand: its first bone, its parent, its first point and how
## many bones it has; how stiff and how thick it is; whether it is hair.
var _first := PackedInt32Array()
var _parent := PackedInt32Array()
var _start := PackedInt32Array()
var _count := PackedInt32Array()
var _stiff := PackedFloat32Array()
var _radius := PackedFloat32Array()
var _hair: Array[bool] = []
## The way a strand slips off a leg that lifts it: the front of a skirt
## forwards, the back of it backwards.
var _slide := PackedVector3Array()
## Pairs of neighbouring strands of one cloth.
var _seams: Array[Vector2i] = []
## One entry a point, in model space: where it was modelled and how far from
## the point above; now, last tick, and the tick before for its speed.
var _shape := PackedVector3Array()
var _long := PackedFloat32Array()
var _rise := PackedFloat32Array()
var _front := PackedFloat32Array()
var _now := PackedVector3Array()
var _was := PackedVector3Array()
var _from := PackedVector3Array()
var _hangs := PackedVector3Array()
var _legs: Array[PackedFloat32Array] = []
var _leg_joints: Array[Vector2i] = []
var _trunk: Array[PackedFloat32Array] = []
var _trunk_joints: Array[Vector2i] = []
## The same limbs this tick: where each begins, and from there to its end.
var _leg_from := PackedVector3Array()
var _leg_way := PackedVector3Array()
var _trunk_from := PackedVector3Array()
var _trunk_way := PackedVector3Array()
var _head: int = 0
var _skull := Vector3(0, 0.12, 0)
var _skull_radius: float = 0.105
var _root := Transform3D.IDENTITY
var _root_speed := Vector3.ZERO
var _falling: float = 0.0
var _tick: int = 0
var _fresh: bool = true


func _init(model: RigModel) -> void:
	_model = model
	_rest = model.bone_rests
	_head = model.bone("head")
	var by_name: Dictionary[String, int] = {}
	for c: int in model.chains.size():
		var chain: Dictionary = model.chains[c]
		var first: int = chain["first"]
		by_name[model.bone_names[first].rstrip("0123456789")] = c
		_first.append(first)
		_parent.append(model.bone_parents[first])
		_start.append(_shape.size())
		_count.append(int(chain["count"]))
		_stiff.append(float(chain["stiff"]) * STIFF)
		_radius.append(float(chain["radius"]))
		_hair.append(model.bone_names[model.bone_parents[first]] == "head")
		_slide.append(chain.get("slide", Vector3.ZERO))
		for k: int in int(chain["count"]) + 1:
			var at: Vector3 = _rest[first + k] if k < int(chain["count"]) else chain["tip"]
			_long.append(0.0 if k == 0 else at.distance_to(_shape[-1]))
			_shape.append(at)
		_limits(c)
	for c: int in model.chains.size():
		var beside: int = _first.find(int(model.chains[c].get("beside", -1)))
		if beside >= 0:
			_seams.append(Vector2i(beside, c))
	if _seams.is_empty():
		_seams_by_name(by_name)
	_now = _shape.duplicate()
	_was = _shape.duplicate()
	_from = _shape.duplicate()
	_hangs = _shape.duplicate()
	for limb: Array in LEGS:
		_leg_joints.append(Vector2i(model.bone(limb[0]), model.bone(limb[1])))
		_legs.append(_thickness(limb))
	for limb: Array in TRUNK:
		_trunk_joints.append(Vector2i(model.bone(limb[0]), model.bone(limb[1])))
		_trunk.append(_thickness(limb))
	_leg_from.resize(LEGS.size())
	_leg_way.resize(LEGS.size())
	_trunk_from.resize(TRUNK.size())
	_trunk_way.resize(TRUNK.size())
	if model.sizes.has(&"skull"):
		var skull: PackedFloat32Array = model.sizes[&"skull"]
		_skull_radius = skull[0]
		_skull = Vector3(skull[1], skull[2], skull[3])


## How far up and to the front each bone of a strand may point.
func _limits(c: int) -> void:
	var whole: float = 0.0
	for k: int in range(1, _count[c] + 1):
		whole += _long[_start[c] + k]
	_rise.append(1.0)
	_front.append(1.0)
	for k: int in range(1, _count[c] + 1):
		var way: Vector3 = (_shape[_start[c] + k] - _shape[_start[c] + k - 1]).normalized()
		# Forward is -z in the model.
		if _hair[c]:
			var tail: bool = whole > LONG_HAIR
			if not tail and k == 1:
				_stiff[c] *= 2.0
			_rise.append(maxf(way.y + 0.04, RISE_TAIL if tail else RISE_LOCK))
			_front.append(maxf(-way.z + 0.10, FRONT_TAIL if tail else FRONT_LOCK))
		else:
			_rise.append(RISE_FRONT if _slide[c].z < 0.0 else lerpf(RISE_BACK.x, RISE_BACK.y, (k - 1.0) / maxf(_count[c] - 1.0, 1.0)))
			_front.append(1.0)


func _thickness(limb: Array) -> PackedFloat32Array:
	return _model.sizes.get(limb[2], PackedFloat32Array([limb[3], limb[4]]))


## Bodies made before strands named their neighbours: apron_l, apron_c and
## apron_r are one cloth.
func _seams_by_name(by_name: Dictionary[String, int]) -> void:
	const SIDES: Array[String] = ["l", "c", "r"]
	for key: String in by_name:
		var cut: int = key.rfind("_")
		if cut < 0 or not SIDES.has(key.substr(cut + 1)):
			continue
		for next: int in range(SIDES.find(key.substr(cut + 1)) + 1, SIDES.size()):
			var other: String = key.substr(0, cut + 1) + SIDES[next]
			if by_name.has(other):
				_seams.append(Vector2i(by_name[key], by_name[other]))
				break


## One tick. `bones` are the joints of the pose, `root` is where the body
## stands in the world. `settle` lets everything come to rest at once.
func swing(bones: Array[Transform3D], root: Transform3D, settle: bool) -> void:
	settle = settle or _fresh
	_fresh = false
	_tick += 1
	# What the body's own travel does to the cloth, as a push in model space:
	# it hangs back as the fighter sets off, swings on as they stop, and
	# trails round behind a turn.
	var into: Basis = root.basis.inverse()
	var speed: Vector3 = (root.origin - _root.origin) / Sim.DT
	if settle or speed.length() > 40.0:
		speed = Vector3.ZERO
		_root = root
		_root_speed = Vector3.ZERO
	var push: Vector3 = (into * (-(speed - _root_speed) / Sim.DT * WEIGHT - speed * AIR)).limit_length(PUSH_MOST)
	var back: Quaternion = (into * _root.basis).orthonormalized().get_rotation_quaternion()
	var trail := Basis(Quaternion.IDENTITY.slerp(back, TRAIL))
	_root = root
	_root_speed = speed
	if not settle:
		push += into * _breeze()

	# Where each strand would hang if it were stiff.
	for c: int in _first.size():
		var parent: Transform3D = bones[_parent[c]]
		var from: Vector3 = _rest[_parent[c]]
		for i: int in range(_start[c], _start[c] + _count[c] + 1):
			_hangs[i] = parent * (_shape[i] - from)
	if settle:
		_now = _hangs.duplicate()
		_from = _hangs.duplicate()
	else:
		for c: int in _first.size():
			var start: int = _start[c]
			var along: Vector3 = (_hangs[start] - trail * _now[start]) * CARRY
			for i: int in range(start, start + _count[c] + 1):
				_now[i] = trail * _now[i] + along
				_from[i] = trail * _from[i] + along
	_was = _now.duplicate()
	_falling = 0.0 if settle else maxf(-speed.y - 1.5, 0.0) * RISE_FALLING
	_find(bones, _leg_joints, _leg_from, _leg_way)
	_find(bones, _trunk_joints, _trunk_from, _trunk_way)
	var pull: Vector3 = (FALL + push) * Sim.DT * Sim.DT
	if settle:
		# Through something thicker than air it comes to rest without swinging:
		# nearer to it after these than after 40 like the ones in a fight, and
		# all of them have to fit into one frame.
		for pass_: int in SETTLES:
			_fly(pull, DRAG_SETTLING)
			_keep(bones)
	else:
		_fly(pull, DRAG)
		_keep(bones)
		_keep(bones)
	if settle:
		_was = _now.duplicate()
		_from = _now.duplicate()


static func _find(bones: Array[Transform3D], joints: Array[Vector2i], from: PackedVector3Array, way: PackedVector3Array) -> void:
	for k: int in joints.size():
		from[k] = bones[joints[k].x].origin
		way[k] = bones[joints[k].y].origin - from[k]


## Air that wanders, in the world.
func _breeze() -> Vector3:
	var t: float = _tick * Sim.DT
	var strong: float = 0.55 + 0.45 * sin(t * 0.83 + sin(t * 0.37) * 1.7)
	return Vector3(sin(t * 0.61) + 0.4, 0.12 * sin(t * 2.3), cos(t * 0.43)) * BREEZE * strong


func _fly(pull: Vector3, drag: float) -> void:
	for c: int in _first.size():
		var start: int = _start[c]
		var stiff: float = _stiff[c]
		_now[start] = _hangs[start]
		for i: int in range(start + 1, start + _count[c] + 1):
			var at: Vector3 = _now[i]
			var moved: Vector3 = at + (at - _from[i]) * drag + pull
			_from[i] = at
			_now[i] = moved.lerp(_now[i - 1] + _hangs[i] - _hangs[i - 1], stiff)


## Neighbours stay neighbours, nothing goes through the body, and every
## strand keeps its length.
func _keep(bones: Array[Transform3D]) -> void:
	for seam: Vector2i in _seams:
		var a: int = _start[seam.x]
		var b: int = _start[seam.y]
		for k: int in range(1, mini(_count[seam.x], _count[seam.y]) + 1):
			var wide: float = _shape[a + k].distance_to(_shape[b + k])
			var gap: Vector3 = _now[b + k] - _now[a + k]
			var far: float = gap.length()
			var want: float = clampf(far, wide * GATHER, wide * GIVE)
			if far > 0.0001 and want != far:
				var fix: Vector3 = gap * ((far - want) / far * 0.5)
				_now[a + k] += fix
				_now[b + k] -= fix
	for c: int in _first.size():
		var start: int = _start[c]
		var radius: float = _radius[c]
		var hair: bool = _hair[c]
		var body: Basis = bones[_parent[c]].basis
		var slide: Vector3 = body * _slide[c]
		var up: Vector3 = body.y
		var held: Vector2 = BEND_HAIR if hair else BEND
		var modelled := Vector3.ZERO
		var above := Vector3.ZERO
		for i: int in range(start + 1, start + _count[c] + 1):
			var p: Vector3 = _off_the_trunk(_now[i], radius, bones) if hair else _off_the_legs(_now[i], radius, slide)
			if p.y < 0.03:
				p.y = 0.03
			var way: Vector3 = (p - _now[i - 1]).normalized()
			# Where this bone would point if the strand were stiff from the
			# bone above it on.
			var was: Vector3 = modelled
			modelled = (_hangs[i] - _hangs[i - 1]).normalized()
			if i > start + 1 or hair:
				var on: Vector3 = modelled
				var most: Vector2 = BEND_TIE
				if i > start + 1:
					var turn: Vector3 = was.cross(above)
					var same: float = was.dot(above)
					on = modelled * same + turn.cross(modelled) + turn * (turn.dot(modelled) / maxf(1.0 + same, 0.05))
					most = held
				var straight: float = way.dot(on)
				if straight < most.x:
					way = on * most.x + (way - on * straight).normalized() * most.y
			var high: float = way.dot(up)
			var most_high: float = minf(_rise[i] + _falling, 0.98)
			if high > most_high:
				way = (way - up * high).normalized() * sqrt(1.0 - most_high * most_high) + up * most_high
			if hair:
				var far: float = -way.dot(body.z)
				if far > _front[i]:
					way = (way + body.z * far).normalized() * sqrt(1.0 - _front[i] * _front[i]) - body.z * _front[i]
			above = way
			_now[i] = _now[i - 1] + way * _long[i]


func _off_the_legs(p: Vector3, radius: float, slide: Vector3) -> Vector3:
	for k: int in _leg_from.size():
		var ab: Vector3 = _leg_way[k]
		var off: Vector3 = p - _leg_from[k]
		var t: float = clampf(off.dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
		off -= ab * t
		var need: float = lerpf(_legs[k][0], _legs[k][1], t) + radius
		var far: float = off.length_squared()
		if far < need * need and far > 0.0000001:
			var way: Vector3 = (off / sqrt(far) + slide * 1.3).normalized()
			var along: float = off.dot(way)
			p += way * (sqrt(maxf(along * along - far + need * need, 0.0)) - along)
	return p


func _off_the_trunk(p: Vector3, radius: float, bones: Array[Transform3D]) -> Vector3:
	for k: int in _trunk_from.size():
		var ab: Vector3 = _trunk_way[k]
		var off: Vector3 = p - _trunk_from[k]
		var t: float = clampf(off.dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
		off -= ab * t
		var need: float = lerpf(_trunk[k][0], _trunk[k][1], t) + radius
		var far: float = off.length_squared()
		if far < need * need and far > 0.0000001:
			p += off * (need / sqrt(far) - 1.0)
	var skull: Vector3 = bones[_head] * _skull
	var from_skull: Vector3 = p - skull
	var far_out: float = from_skull.length()
	if far_out < _skull_radius + radius and far_out > 0.0001:
		p = skull + from_skull * ((_skull_radius + radius) / far_out)
	return p


## Turn where the strands are into bones, `part` of the way from the last
## tick to this one.
func hang(bones: Array[Transform3D], part: float) -> void:
	for c: int in _first.size():
		var start: int = _start[c]
		var parent: Transform3D = bones[_parent[c]]
		var here: Vector3 = parent * (_shape[start] - _rest[_parent[c]])
		for k: int in _count[c]:
			var i: int = start + k
			var was: Vector3 = (parent.basis * (_shape[i + 1] - _shape[i])).normalized()
			var is_now: Vector3 = (_was[i + 1].lerp(_now[i + 1], part) - _was[i].lerp(_now[i], part)).normalized()
			var q := Quaternion.IDENTITY
			if was.dot(is_now) > -0.999:
				q = Quaternion(was, is_now)
			bones[_first[c] + k] = Transform3D(Basis(q) * parent.basis, here)
			here += is_now * _long[i + 1]
