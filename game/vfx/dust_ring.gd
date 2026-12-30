class_name DustRing
extends Node3D
## A flat ring on the floor that steps outward for four drawings: the crack
## and dust of a stamp, or the mark where cover broke.

var _born: int = 0
var _mesh: MeshInstance3D
var _size: float = 1.0


static func make(at: Vector3, size: float, colour: Color) -> DustRing:
	var d := DustRing.new()
	d.position = Vector3(at.x, 0.03, at.z)
	d._size = size
	d._mesh = MeshInstance3D.new()
	d._mesh.mesh = Shapes.ring(0.72, 1.0, 20)
	d._mesh.material_override = Toon.flat(colour)
	d._mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	d.add_child(d._mesh)
	return d


func _ready() -> void:
	_born = Stepped.drawing()
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_mesh.scale = Vector3.ONE * _size * 0.4


func _process(_delta: float) -> void:
	var age: int = Stepped.drawing() - _born
	if age >= 4:
		queue_free()
		return
	_mesh.scale = Vector3.ONE * _size * (0.4 + age * 0.3)
