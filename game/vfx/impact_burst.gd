class_name ImpactBurst
extends Node3D
## A drawn impact mark: a spiky star facing the camera that holds for three
## drawings and is gone. No soft particles.

const SCALES: Array[float] = [0.75, 1.25, 0.9]

var _born: int = 0
var _colours: Array[Color] = []
var _mesh: MeshInstance3D
var _size: float = 1.0


static func make(at: Vector3, size: float, first: Color, second: Color, points: int = 7) -> ImpactBurst:
	var b := ImpactBurst.new()
	b.position = at
	b._size = size
	b._colours = [Color.WHITE, first, second]
	b._mesh = MeshInstance3D.new()
	b._mesh.mesh = Shapes.star(points, 0.28, 0.7)
	var mat: StandardMaterial3D = Toon.flat(Color.WHITE)
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.billboard_keep_scale = true
	mat.no_depth_test = true
	b._mesh.material_override = mat
	b._mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	b.add_child(b._mesh)
	return b


func _ready() -> void:
	_born = Stepped.drawing()
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_show(0)


func _process(_delta: float) -> void:
	var age: int = Stepped.drawing() - _born
	if age >= SCALES.size():
		queue_free()
		return
	_show(age)


func _show(age: int) -> void:
	_mesh.scale = Vector3.ONE * _size * SCALES[age]
	_mesh.rotation.z = age * 0.5
	(_mesh.material_override as StandardMaterial3D).albedo_color = _colours[age]
