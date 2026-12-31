class_name RigBody
extends Node3D
## The drawable fighter: builds a RigModel's meshes, hangs its cloth and
## paints it. RigSolver finds the joints. It knows nothing about the match,
## so the move viewer, the character creator and the game can all use it.
##
## In a match: step() once a tick, which moves the cloth, and draw() once a
## frame, which shows a moment between two ticks. show_pose() does both, for
## a single picture.

const KEY_LIGHT := Vector3(0.45, 0.8, 0.4)
const PAINT: Shader = preload("res://game/characters/rig/drawn_body.gdshader")
const LINE: Shader = preload("res://game/characters/rig/drawn_line.gdshader")
const MARK: Shader = preload("res://game/characters/rig/drawn_mark.gdshader")
const FIGURE: Shader = preload("res://game/characters/rig/painted_body.gdshader")
## Marks drawn on the body, with how many millimetres each kind is brought
## forward so that they stack in the right order. A name ending in ~ is the
## shadow tone of a material (the dark side of a fold) and one ending in ^
## its light tone.
const MARKS: Dictionary[StringName, float] = {
	&"eye": 3.0, &"iris": 4.0, &"pupil": 5.0, &"glint": 6.0, &"mouth": 4.0, &"teeth": 5.0, &"tongue": 5.0,
	&"crease": 3.5, &"line": 6.5, &"brow": 8.0, &"ink": 7.0,
}
const TONE_PULL: float = 4.0
## Patches that lie on another part and take the light like cloth.
const PATCHES: Array[StringName] = [&"hem", &"patch"]
## The two ink lines: metres wide, thinnest and thickest in pixels of a
## 1080-line picture, and how far back in depth.
const CONTOUR: Array[float] = [0.0090, 2.3, 11.0, 0.16]
const INSIDE: Array[float] = [0.0030, 1.1, 4.5, 0.0]
## The same two for a generated body: thin, and as wide in one place as in
## another.
const FIGURE_CONTOUR: Array[float] = [0.0040, 1.7, 7.0, 0.10]
const FIGURE_INSIDE: Array[float] = [0.0022, 1.2, 4.0, 0.0]
## How much of each part catches the light tone and the rim.
const SHEEN: Dictionary[StringName, float] = {
	&"skin": 0.90, &"hair": 0.93, &"metal": 0.72, &"glaze": 0.80, &"glass": 0.70, &"apron": 0.955, &"cape": 0.95, &"leather": 0.94,
}

var model: RigModel
var skeleton: Skeleton3D
var solver: RigSolver
## Model-space transform of every bone in the pose last solved.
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
## The one material of a generated body, and the part each number stands for.
var _figure: ShaderMaterial
var _flesh: RigFlesh
## The body's 21 joints in this model's own list of bones.
var _joint := PackedInt32Array()


## `look` picks the outfit and the colours of the person in it. `overrides`
## recolours named materials (name -> Color): skin, hair, iris, or any part of
## the outfit.
func build(trade: StringName, look: LookRecord, overrides: Dictionary = {}) -> void:
	model = RigModel.load_look(trade, look)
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
		bones.append(Transform3D(Basis.IDENTITY, _rest[i]))
	# Every bone hangs straight from the root: the solver works in the model's
	# own space and nothing has to be undone on the way down.
	for i: int in model.bone_names.size():
		var rest := Transform3D(Basis.IDENTITY, _rest[i])
		skeleton.set_bone_rest(i, rest)
		skin.add_bind(i, rest.affine_inverse())
	# This body places its own parts for the moment being drawn. The engine
	# must not smooth them a second time.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	for node_name: StringName in [&"head", &"hand_l", &"hand_r"]:
		var holder := Node3D.new()
		holder.name = String(node_name).to_pascal_case()
		add_child(holder)
		_rigid[node_name] = holder
	var joints := PackedVector3Array()
	for joint: StringName in RigSolver.NAMES:
		_joint.append(_i(joint))
		joints.append(_rest[_i(joint)])
	solver = RigSolver.new(joints)
	if not model.regions.is_empty():
		_flesh = RigFlesh.new(model)
		for region: String in model.regions:
			colours[StringName(region)] = RigPalette.colour(StringName(region), trade, look, overrides)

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
		if piece.get("painted", false):
			mi.set_surface_override_material(0, _paint_figure())
			continue
		for s: int in mi.mesh.get_surface_count():
			var mat_name: StringName = StringName(piece["mats"][s])
			var c: Color = RigPalette.colour(mat_name, trade, look, overrides)
			colours[mat_name] = c
			if not _by_colour.has(mat_name):
				_by_colour[mat_name] = []
			var m: ShaderMaterial = _mark(mat_name, c) if is_mark(mat_name) else _paint(mat_name, c, piece["lines"][s])
			if is_mark(mat_name):
				mi.cast_shadow = mi.cast_shadow if mi.mesh.get_surface_count() > 1 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_by_colour[mat_name].append(m)
			mi.set_surface_override_material(s, m)
	show_pose(RigPose.new(), true)


static func is_mark(mat_name: StringName) -> bool:
	return MARKS.has(mat_name) or String(mat_name).ends_with("~") or String(mat_name).ends_with("^")


## A flat mark: ink, an eye, the dark side of a fold.
func _mark(mat_name: StringName, c: Color) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = MARK
	m.set_shader_parameter(&"color", c)
	m.set_shader_parameter(&"pull", MARKS.get(mat_name, TONE_PULL) * 0.001)
	materials.append(m)
	return m


## Two tones of paint with the ink line behind it. `line` is the part's own
## weight, 0 for none and about 3 for a big outer shape.
func _paint(mat_name: StringName, c: Color, line: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = PAINT
	m.set_shader_parameter(&"key_dir", KEY_LIGHT.normalized())
	m.set_shader_parameter(&"light_edge", SHEEN.get(mat_name, 2.0))
	m.set_shader_parameter(&"rim_width", 0.0 if PATCHES.has(mat_name) or line <= 0.0 else 0.20)
	m.set_shader_parameter(&"pull", 0.003 if PATCHES.has(mat_name) else 0.0)
	materials.append(m)
	if line > 0.0:
		# Small parts get a finer line than big ones.
		var fine: float = clampf(line / 3.0, 0.45, 1.0)
		var inside: ShaderMaterial = _line(INSIDE, lerpf(0.75, 1.15, fine))
		inside.next_pass = _line(CONTOUR, lerpf(0.60, 1.0, fine))
		m.next_pass = inside
	_tint(m, mat_name, c)
	return m


## A generated body: one material that knows every part and its colour.
func _paint_figure() -> ShaderMaterial:
	if _figure != null:
		return _figure
	_figure = ShaderMaterial.new()
	_figure.shader = FIGURE
	_figure.set_shader_parameter(&"key_dir", KEY_LIGHT.normalized())
	_figure.set_shader_parameter(&"pairs", model.pairs)
	_figure.set_shader_parameter(&"field", model.field)
	materials.append(_figure)
	var inside: ShaderMaterial = _line(FIGURE_INSIDE, 1.0, true)
	inside.next_pass = _line(FIGURE_CONTOUR, 1.0, true)
	_figure.next_pass = inside
	for l: ShaderMaterial in [inside, inside.next_pass]:
		l.set_shader_parameter(&"line_color", RigPalette.INK)
	_tint_figure()
	return _figure


func _tint_figure() -> void:
	var fill := PackedColorArray()
	var shade := PackedColorArray()
	var ink := PackedColorArray()
	for region: String in model.regions:
		var c: Color = colours[StringName(region)]
		fill.append(c)
		shade.append(RigPalette.shadow(StringName(region), c))
		ink.append(RigPalette.ink(c, 0.35))
	_figure.set_shader_parameter(&"fill", fill)
	_figure.set_shader_parameter(&"shade", shade)
	_figure.set_shader_parameter(&"ink", ink)


func _line(kind: Array[float], weight: float, even: bool = false) -> ShaderMaterial:
	var l := ShaderMaterial.new()
	l.shader = LINE
	l.set_shader_parameter(&"swell", 0.0 if even else 1.0)
	l.set_shader_parameter(&"width_m", kind[0] * weight)
	l.set_shader_parameter(&"min_px", kind[1])
	l.set_shader_parameter(&"max_px", kind[2])
	l.set_shader_parameter(&"push", kind[3])
	materials.append(l)
	return l


## Give a material the tones that go with one colour.
func _tint(m: ShaderMaterial, mat_name: StringName, c: Color) -> void:
	if m.shader == MARK:
		m.set_shader_parameter(&"color", c)
		return
	m.set_shader_parameter(&"base_color", c)
	m.set_shader_parameter(&"shadow_color", RigPalette.shadow(mat_name, c))
	m.set_shader_parameter(&"light_color", RigPalette.light(mat_name, c))
	m.set_shader_parameter(&"rim_color", RigPalette.rim(c))
	var inside: ShaderMaterial = m.next_pass as ShaderMaterial
	if inside != null:
		inside.set_shader_parameter(&"line_color", RigPalette.ink(c, 0.55))
		(inside.next_pass as ShaderMaterial).set_shader_parameter(&"line_color", RigPalette.ink(c, 0.12))


## Recolour one named material: skin, hair, iris, or a part of the outfit.
## The shadow tone, the rim and the line follow by themselves, and so do the
## colours that are mixed from skin and hair (brows, the cropped sides).
func set_colour(material: StringName, colour: Color) -> void:
	colours[material] = colour
	if _figure != null and model.regions.has(String(material)):
		_tint_figure()
		return
	for m: ShaderMaterial in _by_colour.get(material, []):
		_tint(m, material, colour)
	if is_mark(material):
		return
	for tone: String in ["~", "^"]:
		var name_of_tone := StringName(String(material) + tone)
		if _by_colour.has(name_of_tone):
			set_colour(name_of_tone, RigPalette.shadow(material, colour) if tone == "~" else RigPalette.light(material, colour))
	if material == &"hair":
		set_colour(&"hair_dark", RigPalette.cropped(colour))
		set_colour(&"brow", RigPalette.brow(colour))
	elif material == &"skin":
		set_colour(&"crease", RigPalette.crease(colour))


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


## One tick of the fight: solve the pose and let cloth and hair swing.
## `root` is where the body stands in the world, so that they feel it speed
## up, stop and turn. `settle` hangs them at rest instead, for a jump to an
## unrelated moment.
func step(p: RigPose, root: Transform3D = Transform3D.IDENTITY, settle: bool = false) -> void:
	if model == null:
		return
	_solve(p)
	if _flesh != null:
		_flesh.step(p.grip_l, p.grip_r, settle)
	_swing(root, settle)


## Show a pose, with the cloth `part` of the way from the last tick to this
## one.
func draw(p: RigPose, part: float = 1.0) -> void:
	if model == null:
		return
	_solve(p)
	if _flesh != null:
		_flesh.place(bones, _rest, part)
	_hang(part)
	for i: int in bones.size():
		skeleton.set_bone_pose_position(i, bones[i].origin)
		skeleton.set_bone_pose_rotation(i, bones[i].basis.get_rotation_quaternion())
	for node_name: StringName in _rigid:
		_rigid[node_name].transform = bones[_i(node_name)]
	_show_drawing(&"face_", p.expression)
	# A model with a jaw that opens has its beard or lower face twice.
	_show_drawing(&"jaw_", &"open" if p.expression == &"shout" else &"closed")
	_show_drawing(&"hand_l_", p.grip_l)
	_show_drawing(&"hand_r_", p.grip_r)


## A single picture of a pose, for tools.
func show_pose(p: RigPose, settle: bool = false) -> void:
	step(p, Transform3D.IDENTITY, settle)
	draw(p)


## Model-space point on the body, for effects: hand_l, foot_r, chest ...
func point(bone_name: StringName) -> Vector3:
	var t: Transform3D = solver.at[RigSolver.NAMES.find(bone_name)] if RigSolver.NAMES.has(bone_name) else bones[_i(bone_name)]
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


func _solve(p: RigPose) -> void:
	solver.solve(p)
	for i: int in RigSolver.JOINTS:
		bones[_joint[i]] = solver.at[i]
	# Where the model's own hands and feet rest otherwise than the solver's.
	for i: int in model.turns:
		bones[i].basis = bones[i].basis * model.turns[i].inverse()


# ---- cloth and hair ---------------------------------------------------------
## Strands whose names differ only in their last part (apron_l, apron_c,
## apron_r) are one piece of cloth, so neighbours keep their distance.
const _SIDES: Array[String] = ["l", "c", "r"]
## How far a cloth may gather between two strands, and how far it may give.
const GATHER: float = 0.82
const GIVE: float = 1.05
## Speed kept from one tick to the next: lower hangs heavier.
const DRAG: float = 0.92
## How much of the body's own speeding up, stopping and turning the cloth
## feels, how hard moving air pushes it back, and the most push there is.
const WEIGHT: float = 0.42
const AIR: float = 1.05
const PUSH_MOST: float = 26.0
const TRAIL: float = 0.55

## Pairs of neighbouring strands: [chain, chain].
var _seams: Array[Vector2i] = []


func _find_seams() -> void:
	var by_name: Dictionary[String, int] = {}
	for c: int in model.chains.size():
		by_name[String(model.bone_names[model.chains[c]["first"]]).rstrip("0123456789")] = c
	for key: String in by_name:
		var cut: int = key.rfind("_")
		if cut < 0 or not _SIDES.has(key.substr(cut + 1)):
			continue
		for next: int in range(_SIDES.find(key.substr(cut + 1)) + 1, _SIDES.size()):
			var other: String = key.substr(0, cut + 1) + _SIDES[next]
			if by_name.has(other):
				_seams.append(Vector2i(by_name[key], by_name[other]))
				break


## Where each strand is, this tick and the last, and the tick before that for
## its speed. Model space.
var _cloth: Array[PackedVector3Array] = []
var _cloth_was: Array[PackedVector3Array] = []
var _cloth_from: Array[PackedVector3Array] = []
var _rests: Array[PackedVector3Array] = []
var _lengths: Array[PackedFloat32Array] = []
var _root := Transform3D.IDENTITY
var _root_speed := Vector3.ZERO


func _measure_cloth() -> void:
	_find_seams()
	for chain: Dictionary in model.chains:
		var first: int = chain["first"]
		var points := PackedVector3Array()
		for k: int in int(chain["count"]):
			points.append(_rest[first + k])
		points.append(chain["tip"])
		var length := PackedFloat32Array([0.0])
		for k: int in range(1, points.size()):
			length.append(points[k].distance_to(points[k - 1]))
		_rests.append(points)
		_lengths.append(length)
		_cloth.append(points.duplicate())
		_cloth_was.append(points.duplicate())
		_cloth_from.append(points.duplicate())


func _swing(root: Transform3D, settle: bool) -> void:
	var total: int = model.chains.size()
	if _cloth.size() != total:
		_measure_cloth()
		settle = true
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
	var trail := Transform3D(Basis(Quaternion.IDENTITY.slerp(back, TRAIL)), Vector3.ZERO)
	_root = root
	_root_speed = speed

	# Where each strand would hang if it were stiff, and the way it would
	# rather slide off a leg: the front of the apron forwards, the back of it
	# backwards.
	var hangs: Array[PackedVector3Array] = []
	var slides: Array[Vector3] = []
	for c: int in total:
		var first: int = model.chains[c]["first"]
		var parent: Transform3D = bones[model.bone_parents[first]]
		var parent_rest: Vector3 = _rest[model.bone_parents[first]]
		var hang := PackedVector3Array()
		for point_: Vector3 in _rests[c]:
			hang.append(parent * (point_ - parent_rest))
		hangs.append(hang)
		var hair: bool = model.bone_names[model.bone_parents[first]] == "head"
		slides.append(Vector3.ZERO if hair else parent.basis.z.normalized() * signf(_rests[c][1].z))
		if settle:
			_cloth[c] = hang.duplicate()
			_cloth_from[c] = hang.duplicate()
		else:
			_cloth_from[c] = trail * _cloth_from[c]
			_cloth[c] = trail * _cloth[c]
		_cloth_was[c] = _cloth[c].duplicate()
	var pull: Vector3 = (Vector3(0, -9.0, 0) + push) * Sim.DT * Sim.DT
	for tick: int in (30 if settle else 1):
		for c: int in total:
			var now: PackedVector3Array = _cloth[c]
			var old: PackedVector3Array = _cloth_from[c]
			var hang: PackedVector3Array = hangs[c]
			var stiff: float = float(model.chains[c]["stiff"]) * 0.28
			now[0] = hang[0]
			for k: int in range(1, now.size()):
				var moving: Vector3 = (now[k] - old[k]) * DRAG
				old[k] = now[k]
				now[k] = (now[k] + moving + pull).lerp(now[k - 1] + (hang[k] - hang[k - 1]), stiff)
			_cloth[c] = now
			_cloth_from[c] = old
		for pass_: int in 2:
			for seam: Vector2i in _seams:
				var a: PackedVector3Array = _cloth[seam.x]
				var b: PackedVector3Array = _cloth[seam.y]
				for k: int in range(1, mini(a.size(), b.size())):
					var wide: float = _rests[seam.x][k].distance_to(_rests[seam.y][k])
					var gap: Vector3 = b[k] - a[k]
					var far: float = gap.length()
					var want: float = clampf(far, wide * GATHER, wide * GIVE)
					if far > 0.0001 and want != far:
						var fix: Vector3 = gap * ((far - want) / far * 0.5)
						a[k] += fix
						b[k] -= fix
				_cloth[seam.x] = a
				_cloth[seam.y] = b
			for c: int in total:
				var now: PackedVector3Array = _cloth[c]
				var radius: float = float(model.chains[c]["radius"])
				for k: int in range(1, now.size()):
					var p: Vector3 = _push_out(now[k], radius, slides[c])
					now[k] = now[k - 1] + (p - now[k - 1]).normalized() * _lengths[c][k]
				_cloth[c] = now
	if settle:
		for c: int in total:
			_cloth_was[c] = _cloth[c].duplicate()
			_cloth_from[c] = _cloth[c].duplicate()


## Turn where the strands are into bones, `part` of the way from the last
## tick to this one.
func _hang(part: float) -> void:
	for c: int in _cloth.size():
		var chain: Dictionary = model.chains[c]
		var first: int = chain["first"]
		var parent: Transform3D = bones[model.bone_parents[first]]
		var basis: Basis = parent.basis
		var here: Vector3 = parent * (_rests[c][0] - _rest[model.bone_parents[first]])
		for k: int in int(chain["count"]):
			var a: Vector3 = _cloth_was[c][k].lerp(_cloth[c][k], part)
			var b: Vector3 = _cloth_was[c][k + 1].lerp(_cloth[c][k + 1], part)
			var was: Vector3 = (basis * (_rests[c][k + 1] - _rests[c][k])).normalized()
			var is_now: Vector3 = (b - a).normalized()
			var q := Quaternion.IDENTITY
			if was.dot(is_now) > -0.999:
				q = Quaternion(was, is_now)
			bones[first + k] = Transform3D(Basis(q) * basis, here)
			here += is_now * _lengths[c][k + 1]


## Keep cloth outside the legs and hips, and long hair outside the trunk,
## the shoulders and the head it grows from.
const _LEGS: Array[Array] = [[&"thigh_l", &"shin_l", 0.128], [&"thigh_r", &"shin_r", 0.128], [&"shin_l", &"foot_l", 0.105], [&"shin_r", &"foot_r", 0.105]]
const _TRUNK: Array[Array] = [[&"spine", &"neck", 0.125], [&"arm_l", &"arm_r", 0.085], [&"neck", &"head", 0.075]]


## `slide` is the way cloth leaves a leg it lies on, or zero for hair, which
## takes the shortest way out.
func _push_out(p: Vector3, radius: float, slide: Vector3) -> Vector3:
	var hair: bool = slide == Vector3.ZERO
	for limb: Array in (_TRUNK if hair else _LEGS):
		var a: Vector3 = bones[_i(limb[0])].origin
		var b: Vector3 = bones[_i(limb[1])].origin
		var ab: Vector3 = b - a
		var t: float = clampf((p - a).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
		var off: Vector3 = p - (a + ab * t)
		var need: float = float(limb[2]) + radius
		var far: float = off.length()
		if far < need and far > 0.0001:
			var way: Vector3 = (off / far + slide * 1.3).normalized()
			var along: float = off.dot(way)
			p += way * (sqrt(maxf(along * along - far * far + need * need, 0.0)) - along)
	if hair:
		var head: Transform3D = bones[_i(&"head")]
		var skull: Vector3 = head * Vector3(0, 0.12, 0.0)
		var from_skull: Vector3 = p - skull
		if from_skull.length() < 0.105 + radius and from_skull.length() > 0.0001:
			p = skull + from_skull.normalized() * (0.105 + radius)
	if p.y < 0.03:
		p.y = 0.03
	return p
