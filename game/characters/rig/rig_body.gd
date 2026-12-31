class_name RigBody
extends Node3D
## The drawable fighter: stands a RigModel up, hangs its cloth and paints it. RigSolver finds the joints. It knows nothing about the match,
## so the move viewer, the character creator and the game can all use it.
##
## In a match: step() once a tick, which moves the cloth, and draw() once a
## frame, which shows a moment between two ticks. show_pose() does both, for
## a single picture.

const KEY_LIGHT := Vector3(0.45, 0.8, 0.4)
const PAINT: Shader = preload("res://game/characters/rig/painted_body.gdshader")
const LINE: Shader = preload("res://game/characters/rig/drawn_line.gdshader")
## The two ink lines: metres wide, thinnest and thickest in pixels of a
## 1080-line picture, and how far back in depth. The first runs round the
## whole figure, the second wherever one part of it overlaps another.
const CONTOUR: Array[float] = [0.0040, 1.7, 7.0, 0.10]
const INSIDE: Array[float] = [0.0022, 1.2, 4.0, 0.0]
## Where each expression is on the map of faces.
const FACES: Dictionary[StringName, Vector2] = {
	&"calm": Vector2(0, 0), &"fierce": Vector2(1, 0), &"shout": Vector2(2, 0), &"grit": Vector2(0, 1), &"pain": Vector2(1, 1), &"out": Vector2(2, 1),
}

var model: RigModel
var skeleton: Skeleton3D
var solver: RigSolver
## Model-space transform of every bone in the pose last solved.
var bones: Array[Transform3D] = []
var materials: Array[ShaderMaterial] = []
## The colour of every named part of this body. Change one with
## set_colour(); RigPalette.settings() lists the names.
var colours: Dictionary[StringName, Color] = {}
## Eyes shut for a moment. Only a calm face blinks.
var blink: bool = false

var _index: Dictionary[StringName, int] = {}
var _rest: PackedVector3Array
## The one material that knows every part of the body and its colour.
var _figure: ShaderMaterial
var _flesh: RigFlesh
var _cloth: RigCloth
## The body's 21 joints in this model's own list of bones.
var _joint := PackedInt32Array()


## `look` picks the outfit and the colours of the person in it. `overrides`
## recolours named parts (name -> Color): skin, hair, iris, seam, or any part of
## the outfit.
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
	var joints := PackedVector3Array()
	for joint: StringName in RigSolver.NAMES:
		_joint.append(_i(joint))
		joints.append(_rest[_i(joint)])
	solver = RigSolver.new(joints)
	_cloth = RigCloth.new(model)
	_flesh = RigFlesh.new(model)
	for part: String in Array(model.regions) + ["iris", "seam"]:
		colours[StringName(part)] = RigPalette.colour(StringName(part), trade, look, overrides)
	var mi := MeshInstance3D.new()
	mi.mesh = model.mesh
	skeleton.add_child(mi)
	mi.skin = skin
	mi.skeleton = mi.get_path_to(skeleton) if is_inside_tree() else ^".."
	mi.set_surface_override_material(0, _paint())
	show_pose(RigPose.new(), true)


func _paint() -> ShaderMaterial:
	_figure = ShaderMaterial.new()
	_figure.shader = PAINT
	_figure.set_shader_parameter(&"key_dir", KEY_LIGHT.normalized())
	_figure.set_shader_parameter(&"pairs", model.pairs)
	_figure.set_shader_parameter(&"field", model.field)
	_figure.set_shader_parameter(&"shines", model.shines)
	if model.faces != null:
		_figure.set_shader_parameter(&"faces", model.faces)
		_figure.set_shader_parameter(&"face_box", Vector4(model.face_box[0], model.face_box[1], model.face_box[2], model.face_box[3]))
		_figure.set_shader_parameter(&"brow_line", model.face_box[4])
		_figure.set_shader_parameter(&"face_back", model.face_box[5])
		_figure.set_shader_parameter(&"face_part", model.regions.find("skin"))
	materials.append(_figure)
	var inside: ShaderMaterial = _line(INSIDE)
	inside.next_pass = _line(CONTOUR)
	_figure.next_pass = inside
	_tint()
	return _figure


func _tint() -> void:
	_figure.set_shader_parameter(&"iris_color", colours.get(&"iris", Color("4a484e")))
	var fill := PackedColorArray()
	var shade := PackedColorArray()
	var ink := PackedColorArray()
	var shine := PackedColorArray()
	for region: String in model.regions:
		var c: Color = colours[StringName(region)]
		fill.append(c)
		shade.append(RigPalette.shade(StringName(region), c))
		ink.append(RigPalette.pen(c))
		shine.append(RigPalette.gloss(c) if region == "hair" else colours.get(&"seam", c))
	_figure.set_shader_parameter(&"fill", fill)
	_figure.set_shader_parameter(&"shade", shade)
	_figure.set_shader_parameter(&"ink", ink)
	_figure.set_shader_parameter(&"shine", shine)


func _line(kind: Array[float]) -> ShaderMaterial:
	var l := ShaderMaterial.new()
	l.shader = LINE
	l.set_shader_parameter(&"line_color", RigPalette.INK)
	l.set_shader_parameter(&"swell", 0.0)
	l.set_shader_parameter(&"width_m", kind[0])
	l.set_shader_parameter(&"min_px", kind[1])
	l.set_shader_parameter(&"max_px", kind[2])
	l.set_shader_parameter(&"push", kind[3])
	materials.append(l)
	return l


## Recolour one named part: skin, hair, iris, seam, or a part of the outfit.
## Its shadow tone and its line follow by themselves.
func set_colour(part: StringName, colour: Color) -> void:
	colours[part] = colour
	_tint()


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
	_flesh.step(p.grip_l, p.grip_r, settle)
	_cloth.swing(bones, root, settle)


## Show a pose, with the cloth `part` of the way from the last tick to this
## one.
func draw(p: RigPose, part: float = 1.0) -> void:
	if model == null:
		return
	_solve(p)
	_flesh.place(bones, _rest, part)
	_cloth.hang(bones, part)
	for i: int in bones.size():
		skeleton.set_bone_pose_position(i, bones[i].origin)
		skeleton.set_bone_pose_rotation(i, bones[i].basis.get_rotation_quaternion())
	var mood: Vector2 = FACES.get(p.expression, Vector2.ZERO)
	_figure.set_shader_parameter(&"brows", mood)
	_figure.set_shader_parameter(&"eyes", FACES[&"out"] if blink and p.expression == &"calm" else mood)
	_figure.set_shader_parameter(&"mouth", mood)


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


func _solve(p: RigPose) -> void:
	solver.solve(p)
	for i: int in RigSolver.JOINTS:
		bones[_joint[i]] = solver.at[i]
	# Where the model's own hands and feet rest otherwise than the solver's.
	for i: int in model.turns:
		bones[i].basis = bones[i].basis * model.turns[i].inverse()
