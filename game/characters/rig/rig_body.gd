class_name RigBody
extends Node3D
## The drawable fighter: builds a RigModel's meshes and turns a RigPose into
## joints. It knows nothing about the match, so the move viewer, the
## character creator and the game can all use it.
##
## Call show_pose() once per drawing. Nothing is blended between calls.

const KEY_LIGHT := Vector3(0.45, 0.8, 0.4)
const DECALS: Array[StringName] = [&"eye", &"iris", &"pupil", &"glint", &"line", &"crease", &"brow", &"mouth"]
## Seconds one drawing lasts, and how finely the cloth is stepped inside it.
const DRAWING: float = 1.0 / 12.0
const CLOTH_STEPS: int = 4

var model: RigModel
var skeleton: Skeleton3D
## Model-space transform of every bone on the current drawing.
var bones: Array[Transform3D] = []
var materials: Array[ShaderMaterial] = []
## The colour of every named material on this body. Change one with
## set_colour(); RigPalette.settings() lists the names.
var colours: Dictionary[StringName, Color] = {}

var _index: Dictionary[StringName, int] = {}
var _rest: PackedVector3Array
var _rigid: Dictionary[StringName, Node3D] = {}
var _swaps: Dictionary[StringName, MeshInstance3D] = {}
var _by_colour: Dictionary[StringName, Array] = {}
var _cloth_now: Array[PackedVector3Array] = []
var _cloth_old: Array[PackedVector3Array] = []
var _cloth_ready: bool = false
var _arm: float = 0.51
var _upper: float
var _fore: float
var _thigh: float
var _shin: float


## `overrides` recolours named materials (name -> Color): skin, hair, iris,
## or any part of the outfit.
func build(trade: StringName, look: LookRecord, overrides: Dictionary = {}) -> void:
	model = RigModel.load_trade(trade)
	if model == null:
		push_error("RigBody: no model for %s" % trade)
		return
	_rest = model.bone_rests
	skeleton = Skeleton3D.new()
	skeleton.name = "Skeleton"
	add_child(skeleton)
	var skin := Skin.new()
	for i: int in model.bone_names.size():
		var bone_name: String = model.bone_names[i]
		_index[StringName(bone_name)] = i
		skeleton.add_bone(bone_name)
		var parent: int = model.bone_parents[i]
		skeleton.set_bone_parent(i, parent)
		skeleton.set_bone_rest(i, Transform3D(Basis.IDENTITY, _rest[i] - (_rest[parent] if parent >= 0 else Vector3.ZERO)))
		skin.add_bind(i, Transform3D(Basis.IDENTITY, -_rest[i]))
		bones.append(Transform3D(Basis.IDENTITY, _rest[i]))
	for node_name: StringName in [&"head", &"hand_l", &"hand_r"]:
		var holder := Node3D.new()
		holder.name = String(node_name).to_pascal_case()
		add_child(holder)
		_rigid[node_name] = holder
	_upper = _rest[_i(&"arm_r")].distance_to(_rest[_i(&"fore_r")])
	_fore = _rest[_i(&"fore_r")].distance_to(_rest[_i(&"hand_r")])
	_thigh = _rest[_i(&"thigh_r")].distance_to(_rest[_i(&"shin_r")])
	_shin = _rest[_i(&"shin_r")].distance_to(_rest[_i(&"foot_r")])
	_arm = _upper + _fore

	for piece: Dictionary in model.pieces:
		var mi := MeshInstance3D.new()
		mi.mesh = piece["mesh"]
		var node: StringName = StringName(piece["node"])
		var group: StringName = StringName(piece["group"])
		if node == &"":
			skeleton.add_child(mi)
			mi.skin = skin
			mi.skeleton = mi.get_path_to(skeleton) if is_inside_tree() else ^".."
		else:
			_rigid[node].add_child(mi)
		if group != &"":
			mi.name = String(group)
			mi.visible = false
			_swaps[group] = mi
			if String(group).begins_with("face"):
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for s: int in mi.mesh.get_surface_count():
			var mat_name: StringName = StringName(piece["mats"][s])
			var c: Color = RigPalette.colour(mat_name, trade, look, overrides)
			colours[mat_name] = c
			if not _by_colour.has(mat_name):
				_by_colour[mat_name] = []
			if DECALS.has(mat_name):
				var drawn: StandardMaterial3D = Toon.flat(c)
				_by_colour[mat_name].append(drawn)
				mi.set_surface_override_material(s, drawn)
				continue
			var m: ShaderMaterial = Toon.material(c, RigPalette.shadow(mat_name, c), piece["lines"][s])
			m.set_shader_parameter(&"key_dir", KEY_LIGHT.normalized())
			m.set_shader_parameter(&"rim_width", 0.0 if mat_name in [&"rope", &"wrap", &"pad", &"hem"] else 0.22)
			m.set_shader_parameter(&"rim_color", c.lightened(0.5))
			materials.append(m)
			_by_colour[mat_name].append(m)
			mi.set_surface_override_material(s, m)
	show_pose(RigPose.new(), true)


## Recolour one named material: skin, hair, iris, or a part of the outfit.
## The shadow tone, the rim and the line follow by themselves, and so do the
## colours that are mixed from skin and hair (brows, the cropped sides).
func set_colour(material: StringName, colour: Color) -> void:
	colours[material] = colour
	for m: Material in _by_colour.get(material, []):
		if m is StandardMaterial3D:
			(m as StandardMaterial3D).albedo_color = colour
			continue
		var toon: ShaderMaterial = m as ShaderMaterial
		toon.set_shader_parameter(&"base_color", colour)
		toon.set_shader_parameter(&"shadow_color", RigPalette.shadow(material, colour))
		toon.set_shader_parameter(&"rim_color", colour.lightened(0.5))
		if toon.next_pass is ShaderMaterial:
			(toon.next_pass as ShaderMaterial).set_shader_parameter(&"line_color", Toon.line_of(colour))
	if material == &"hair":
		set_colour(&"hair_dark", colour.darkened(0.22))
		set_colour(&"brow", colour.darkened(0.35))
	elif material == &"skin":
		set_colour(&"crease", RigPalette.shadow(&"skin", colour).darkened(0.16))


func _i(bone_name: StringName) -> int:
	return _index[bone_name]


func set_key_light(direction: Vector3, flash: float = 0.0, flash_colour: Color = Color.WHITE) -> void:
	for m: ShaderMaterial in materials:
		m.set_shader_parameter(&"key_dir", direction)
		m.set_shader_parameter(&"flash", flash)
		m.set_shader_parameter(&"flash_color", flash_colour)


## Light the fighter from up and beside the camera, whatever the arena sun
## does, so the face always reads.
static func key_light_for(cam: Camera3D) -> Vector3:
	if cam == null:
		return KEY_LIGHT.normalized()
	var b: Basis = cam.global_transform.basis
	return (b.x * 0.55 + Vector3.UP * 0.75 + b.z * 0.5).normalized()


## Draw a pose. `settle` snaps cloth and hair to rest instead of letting them
## swing from the last drawing; use it when jumping to an unrelated moment.
## `wind` is air rushing past the fighter, in model space, metres a second.
func show_pose(p: RigPose, settle: bool = false, wind: Vector3 = Vector3.ZERO) -> void:
	if model == null:
		return
	_solve(p)
	_swing(settle or not _cloth_ready, wind)
	for i: int in bones.size():
		var parent: int = model.bone_parents[i]
		var local: Transform3D = bones[parent].affine_inverse() * bones[i] if parent >= 0 else bones[i]
		skeleton.set_bone_pose(i, local)
	_rigid[&"head"].transform = bones[_i(&"head")]
	_rigid[&"hand_l"].transform = bones[_i(&"hand_l")]
	_rigid[&"hand_r"].transform = bones[_i(&"hand_r")]
	_show_drawing(&"face_", p.expression)
	# A model with a jaw that opens has its beard or lower face twice.
	_show_drawing(&"jaw_", &"open" if p.expression == &"shout" else &"closed")
	_show_drawing(&"hand_l_", p.grip_l)
	_show_drawing(&"hand_r_", p.grip_r)


## Model-space point on the body, for effects: hand_l, foot_r, chest ...
func point(bone_name: StringName) -> Vector3:
	var t: Transform3D = bones[_i(bone_name)]
	if bone_name == &"hand_l" or bone_name == &"hand_r":
		return t * Vector3(0, -0.09, -0.02)
	if bone_name == &"foot_l" or bone_name == &"foot_r":
		return t * Vector3(0, -0.05, -0.06)
	return t.origin


func _show_drawing(prefix: StringName, which: StringName) -> void:
	var want: String = String(prefix) + String(which)
	for key: StringName in _swaps:
		if String(key).begins_with(prefix):
			_swaps[key].visible = String(key) == want


# ---- joints ---------------------------------------------------------------

static func _flip(v: Vector3) -> Vector3:
	return Vector3(v.x, v.y, -v.z)


static func _turn(deg: Vector3) -> Basis:
	return Basis.from_euler(Vector3(deg_to_rad(-deg.x), deg_to_rad(deg.y), deg_to_rad(-deg.z)), EULER_ORDER_YXZ)


## The rotation that carries one direction and side onto another.
static func _frame(dir: Vector3, side: Vector3) -> Basis:
	var y: Vector3 = dir.normalized()
	var x: Vector3 = side - y * side.dot(y)
	if x.length_squared() < 0.0001:
		x = Vector3.RIGHT - y * y.x if absf(y.x) < 0.9 else Vector3.BACK - y * y.z
	x = x.normalized()
	return Basis(x, y, x.cross(y))


static func _carry(rest_dir: Vector3, rest_side: Vector3, dir: Vector3, side: Vector3) -> Basis:
	return _frame(dir, side) * _frame(rest_dir, rest_side).inverse()


func _set_bone(bone_name: StringName, origin: Vector3, basis: Basis) -> void:
	bones[_i(bone_name)] = Transform3D(basis, origin)


func _solve(p: RigPose) -> void:
	var whole := Basis(Vector3.UP, deg_to_rad(p.turn))
	var hip_b: Basis = whole * _turn(p.hip_rot)
	var hip_at: Vector3 = whole * _flip(p.hip) + Vector3(0, _rest[_i(&"hips")].y - 0.90, 0)
	_set_bone(&"hips", hip_at, hip_b)
	var last: StringName = &"hips"
	for step: Array in [[&"spine", 0.35], [&"chest", 0.75]]:
		var b: Basis = hip_b * _turn(p.trunk * step[1])
		_set_bone(step[0], bones[_i(last)] * (_rest[_i(step[0])] - _rest[_i(last)]), b)
		last = step[0]
	var chest_b: Basis = hip_b * _turn(p.trunk)
	bones[_i(&"chest")].basis = chest_b
	var head_b: Basis = whole * _turn(p.look)
	var neck_b := Basis(chest_b.get_rotation_quaternion().slerp(head_b.get_rotation_quaternion(), 0.4))
	_set_bone(&"neck", bones[_i(&"chest")] * (_rest[_i(&"neck")] - _rest[_i(&"chest")]), neck_b)
	_set_bone(&"head", bones[_i(&"neck")] * (_rest[_i(&"head")] - _rest[_i(&"neck")]), head_b)
	_solve_arm("l", whole, p.hand_l, p.elbow_l, p.aim_l, p.face_l, p.stretch_l)
	_solve_arm("r", whole, p.hand_r, p.elbow_r, p.aim_r, p.face_r, p.stretch_r)
	_solve_leg("l", whole, p.foot_l, p.step_l, p.knee_l, p.stretch_leg_l)
	_solve_leg("r", whole, p.foot_r, p.step_r, p.knee_r, p.stretch_leg_r)


func _solve_arm(s: String, whole: Basis, reach: Vector3, elbow: Vector3, aim: Vector3, palm: Vector3, stretch: float) -> void:
	var sx: float = 1.0 if s == "r" else -1.0
	var clav: StringName = StringName("clav_" + s)
	var arm: StringName = StringName("arm_" + s)
	var fore: StringName = StringName("fore_" + s)
	var hand: StringName = StringName("hand_" + s)
	var chest: Transform3D = bones[_i(&"chest")]
	var offset: Vector3 = whole * _flip(reach)
	# The shoulder girdle follows a hand that reaches up, across or forward.
	var clav_at: Vector3 = chest * (_rest[_i(clav)] - _rest[_i(&"chest")])
	var socket: Vector3 = chest.basis * (_rest[_i(arm)] - _rest[_i(clav)])
	var pull: Vector3 = offset / _arm
	var out: Vector3 = chest.basis.x * sx
	pull -= out * pull.dot(out) * 0.6
	pull += chest.basis.y * 0.35
	var shifted: Vector3 = (socket + pull.limit_length(1.0) * 0.052).normalized() * socket.length()
	var clav_b: Basis = Basis(Quaternion(socket.normalized(), shifted.normalized())) * chest.basis
	_set_bone(clav, clav_at, clav_b)
	var shoulder: Vector3 = clav_at + shifted
	var target: Vector3 = shoulder + offset
	var side: Vector3 = whole * _flip(elbow)
	var up_len: float = _upper * stretch
	var fo_len: float = _fore * stretch
	var joint: Vector3 = _bend(shoulder, target, side, up_len, fo_len)
	var reachable: Vector3 = target
	if shoulder.distance_to(target) > (up_len + fo_len) * 0.999:
		reachable = shoulder + (target - shoulder).normalized() * (up_len + fo_len) * 0.999
	var rest_dir: Vector3 = (_rest[_i(fore)] - _rest[_i(arm)]).normalized()
	var up_dir: Vector3 = (joint - shoulder).normalized()
	var fo_dir: Vector3 = (reachable - joint).normalized()
	var arm_b: Basis = _carry(rest_dir, Vector3.BACK, up_dir, side)
	var fore_b: Basis = _carry(rest_dir, Vector3.BACK, fo_dir, side)
	if stretch != 1.0:
		arm_b = arm_b * _lengthen(rest_dir, stretch)
		fore_b = fore_b * _lengthen(rest_dir, stretch)
	_set_bone(arm, shoulder, arm_b)
	_set_bone(fore, joint, fore_b)
	# Hand space: fingers along -Y, palm towards -Z.
	var fingers: Vector3 = whole * _flip(aim) if aim != Vector3.ZERO else fo_dir
	var facing: Vector3 = whole * _flip(palm) if palm != Vector3.ZERO else (-chest.basis.x * sx + chest.basis.z * 0.35)
	var hy: Vector3 = -fingers.normalized()
	var hz: Vector3 = -facing
	hz -= hy * hz.dot(hy)
	if hz.length_squared() < 0.0004:
		hz = chest.basis.z - hy * chest.basis.z.dot(hy)
	hz = hz.normalized()
	_set_bone(hand, reachable, Basis(hy.cross(hz), hy, hz))


func _solve_leg(s: String, whole: Basis, spot: Vector3, step: Vector3, knee: Vector3, stretch: float) -> void:
	var thigh: StringName = StringName("thigh_" + s)
	var shin: StringName = StringName("shin_" + s)
	var foot: StringName = StringName("foot_" + s)
	var toe: StringName = StringName("toe_" + s)
	var hips: Transform3D = bones[_i(&"hips")]
	var top: Vector3 = hips * (_rest[_i(thigh)] - _rest[_i(&"hips")])
	# Lifting the heel turns the foot around the ball, not the ankle.
	var yaw := Basis(Vector3.UP, deg_to_rad(step.y))
	var foot_b: Basis = whole * yaw * Basis(Vector3.RIGHT, deg_to_rad(-step.x)) * Basis(Vector3.BACK, deg_to_rad(-step.z))
	var ankle_up := Vector3(0, _rest[_i(foot)].y, 0.0)
	var ball := Vector3(0, 0, -0.125)
	var floor_at: Vector3 = whole * _flip(spot)
	var pivot: Vector3 = floor_at + whole * yaw * ball
	var ankle: Vector3 = pivot + foot_b * (ankle_up - ball)
	var out: float = clampf(step.y, -80, 80)
	var side: Vector3 = whole * _flip(knee) if knee != Vector3.ZERO \
		else (whole * Basis(Vector3.UP, deg_to_rad(out)) * Vector3.FORWARD + hips.basis * Vector3.FORWARD * 0.35)
	var t_len: float = _thigh * stretch
	var s_len: float = _shin * stretch
	var joint: Vector3 = _bend(top, ankle, side, t_len, s_len)
	if top.distance_to(ankle) > (t_len + s_len) * 0.999:
		ankle = top + (ankle - top).normalized() * (t_len + s_len) * 0.999
	var t_rest: Vector3 = (_rest[_i(shin)] - _rest[_i(thigh)]).normalized()
	var s_rest: Vector3 = (_rest[_i(foot)] - _rest[_i(shin)]).normalized()
	var thigh_b: Basis = _carry(t_rest, Vector3.FORWARD, (joint - top).normalized(), side)
	var shin_b: Basis = _carry(s_rest, Vector3.FORWARD, (ankle - joint).normalized(), side)
	if stretch != 1.0:
		thigh_b = thigh_b * _lengthen(t_rest, stretch)
		shin_b = shin_b * _lengthen(s_rest, stretch)
	_set_bone(thigh, top, thigh_b)
	_set_bone(shin, joint, shin_b)
	_set_bone(foot, ankle, foot_b)
	# Toes stay flat on the floor while the heel is up.
	var toe_b: Basis = whole * yaw * Basis(Vector3.RIGHT, deg_to_rad(-step.x * 0.25)) if step.x > 0.0 and spot.y < 0.04 else foot_b
	_set_bone(toe, Transform3D(foot_b, ankle) * (_rest[_i(toe)] - _rest[_i(foot)]), toe_b)


static func _lengthen(axis: Vector3, amount: float) -> Basis:
	# Scale along one axis, thinning the limb a little: a drawn smear.
	var thin: float = lerpf(1.0, 1.0 / amount, 0.35)
	var a: Vector3 = axis.normalized()
	var x: Vector3 = Vector3.RIGHT * thin + a * a.x * (amount - thin)
	var y: Vector3 = Vector3.UP * thin + a * a.y * (amount - thin)
	var z: Vector3 = Vector3.BACK * thin + a * a.z * (amount - thin)
	return Basis(x, y, z)


## Where the middle joint of a two-part limb goes.
static func _bend(root: Vector3, tip: Vector3, side: Vector3, a: float, b: float) -> Vector3:
	var to: Vector3 = tip - root
	var d: float = clampf(to.length(), absf(a - b) + 0.02, (a + b) * 0.999)
	var dir: Vector3 = to.normalized() if to.length_squared() > 0.000001 else Vector3.DOWN
	var x: float = (a * a - b * b + d * d) / (2.0 * d)
	var h: float = sqrt(maxf(0.0, a * a - x * x))
	var s: Vector3 = side - dir * side.dot(dir)
	if s.length_squared() < 0.0001:
		s = Vector3.BACK - dir * dir.z
	return root + dir * x + s.normalized() * h


# ---- cloth and hair ---------------------------------------------------------

func _swing(settle: bool, wind: Vector3) -> void:
	if _cloth_now.size() != model.chains.size():
		_cloth_now.resize(model.chains.size())
		_cloth_old.resize(model.chains.size())
		settle = true
	_cloth_ready = true
	for c: int in model.chains.size():
		var chain: Dictionary = model.chains[c]
		var first: int = chain["first"]
		var count: int = chain["count"]
		var parent: Transform3D = bones[model.bone_parents[first]]
		var parent_rest: Vector3 = _rest[model.bone_parents[first]]
		var is_hair: bool = model.bone_names[model.bone_parents[first]] == "head"
		var rest_pts := PackedVector3Array()
		for k: int in count:
			rest_pts.append(_rest[first + k])
		rest_pts.append(chain["tip"])
		# Where the strand would hang if it were stiff.
		var hang := PackedVector3Array()
		for r: Vector3 in rest_pts:
			hang.append(parent * (r - parent_rest))
		if settle:
			_cloth_now[c] = hang.duplicate()
			_cloth_old[c] = hang.duplicate()
		var now: PackedVector3Array = _cloth_now[c]
		var old: PackedVector3Array = _cloth_old[c]
		var dt: float = DRAWING / CLOTH_STEPS
		for step: int in (CLOTH_STEPS * 6 if settle else CLOTH_STEPS):
			now[0] = hang[0]
			for k: int in range(1, now.size()):
				var v: Vector3 = (now[k] - old[k]) * 0.86
				old[k] = now[k]
				var pull: Vector3 = Vector3(0, -9.0, 0) + wind * 2.2
				var length: float = rest_pts[k].distance_to(rest_pts[k - 1])
				var p: Vector3 = now[k] + v + pull * dt * dt
				p = p.lerp(now[k - 1] + (hang[k] - hang[k - 1]), float(chain["stiff"]) * 0.35)
				p = _push_out(p, float(chain["radius"]), is_hair)
				now[k] = now[k - 1] + (p - now[k - 1]).normalized() * length
		_cloth_now[c] = now
		_cloth_old[c] = old
		var basis: Basis = parent.basis.orthonormalized()
		for k: int in count:
			var was: Vector3 = (basis * (rest_pts[k + 1] - rest_pts[k])).normalized()
			var is_now: Vector3 = (now[k + 1] - now[k]).normalized()
			var q := Quaternion.IDENTITY
			if was.dot(is_now) > -0.999:
				q = Quaternion(was, is_now)
			bones[first + k] = Transform3D(Basis(q) * basis, now[k])


## Keep cloth outside the legs and hips, and long hair outside the trunk,
## the shoulders and the head it grows from.
const _LEGS: Array[Array] = [[&"thigh_l", &"shin_l", 0.115], [&"thigh_r", &"shin_r", 0.115], [&"shin_l", &"foot_l", 0.10], [&"shin_r", &"foot_r", 0.10]]
const _TRUNK: Array[Array] = [[&"spine", &"neck", 0.125], [&"arm_l", &"arm_r", 0.085], [&"neck", &"head", 0.075]]


func _push_out(p: Vector3, radius: float, hair: bool = false) -> Vector3:
	for limb: Array in (_TRUNK if hair else _LEGS):
		var a: Vector3 = bones[_i(limb[0])].origin
		var b: Vector3 = bones[_i(limb[1])].origin
		var ab: Vector3 = b - a
		var t: float = clampf((p - a).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
		var off: Vector3 = p - (a + ab * t)
		var need: float = float(limb[2]) + radius
		if off.length() < need and off.length() > 0.0001:
			p += off.normalized() * (need - off.length())
	if hair:
		var head: Transform3D = bones[_i(&"head")]
		var skull: Vector3 = head * Vector3(0, 0.12, 0.0)
		var from_skull: Vector3 = p - skull
		if from_skull.length() < 0.105 + radius and from_skull.length() > 0.0001:
			p = skull + from_skull.normalized() * (0.105 + radius)
	if p.y < 0.03:
		p.y = 0.03
	return p
