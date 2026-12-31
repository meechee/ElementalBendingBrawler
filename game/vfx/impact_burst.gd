class_name ImpactBurst
extends Node3D
## A drawn impact mark that faces the camera, holds for three drawings and is
## gone: a spiked star with a dark edge and a white-hot heart, and a ring of
## short dashes thrown outward from it. No soft particles.

const SCALES: Array[float] = [0.62, 1.0, 0.74]
## Where the dashes are on each drawing, as a multiple of the star's size.
const THROW: Array[float] = [0.55, 1.05, 1.5]
const DASH: Array[float] = [1.0, 0.85, 0.5]
const EDGE := Color(0.16, 0.13, 0.17)

var _born: int = 0
var _shown: int = -1
var _colours: Array[Color] = []
var _size: float = 1.0
var _edge: MeshInstance3D
var _star: MeshInstance3D
var _heart: MeshInstance3D
var _dashes: MeshInstance3D


static func make(at: Vector3, size: float, first: Color, second: Color, points: int = 7) -> ImpactBurst:
	var b := ImpactBurst.new()
	b.position = at
	b._size = size
	b._colours = [Color.WHITE, first, second]
	var star: ArrayMesh = Shapes.star(points, 0.28, 0.7)
	b._edge = b._layer(Shapes.star(points, 0.335, 0.78), EDGE, 0)
	b._star = b._layer(star, Color.WHITE, 1)
	b._heart = b._layer(Shapes.star(points, 0.13, 0.36), Color.WHITE, 2)
	b._dashes = b._layer(_dash_ring(points + 2), Color.WHITE, 1)
	return b


## Thin wedges pointing outward on a circle of radius one.
static func _dash_ring(count: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in count:
		var a: float = TAU * (i + 0.5) / count
		var out := Vector3(cos(a), sin(a), 0.0)
		var side := Vector3(-out.y, out.x, 0.0)
		var long: float = 0.34 if i % 2 == 0 else 0.22
		for p: Vector3 in [out - side * 0.045, out + side * 0.045, out * (1.0 + long)]:
			st.set_normal(Vector3.BACK)
			st.add_vertex(p)
	return st.commit()


func _layer(mesh: Mesh, colour: Color, order: int) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	var mat: StandardMaterial3D = Toon.flat(colour)
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.billboard_keep_scale = true
	mat.no_depth_test = true
	mat.render_priority = order
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


func _ready() -> void:
	_born = Stepped.drawing()
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_show(0)


func _process(_delta: float) -> void:
	var age: int = Stepped.drawing() - _born
	if age >= SCALES.size() or age < 0:
		queue_free()
		return
	if age != _shown:
		_show(age)


func _show(age: int) -> void:
	_shown = age
	var turn: float = age * 0.5
	for mi: MeshInstance3D in [_edge, _star, _heart]:
		mi.scale = Vector3.ONE * _size * SCALES[age]
		mi.rotation.z = turn
	(_star.material_override as StandardMaterial3D).albedo_color = _colours[age]
	# First drawing: all white, the flash. Then the colour with a white
	# heart. Last: only the colour and the dashes, already leaving.
	_heart.visible = age == 1
	_heart.rotation.z = turn + 0.4
	_edge.visible = age < 2
	_dashes.scale = Vector3.ONE * _size * THROW[age]
	_dashes.rotation.z = turn * 0.4
	(_dashes.material_override as StandardMaterial3D).albedo_color = Color.WHITE if age < 2 else _colours[age]
	_dashes.visible = DASH[age] > 0.0
