extends Node3D
## The Tidewright's skipping stone: a round frosted disc with a foam rim.

var _body: Node3D


func setup(def: ElementDef, data: MoveData) -> void:
	_body = Node3D.new()
	add_child(_body)
	var core := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = data.radius
	sphere.height = data.radius * 0.7
	sphere.radial_segments = 12
	sphere.rings = 4
	core.mesh = sphere
	core.material_override = Toon.flat(def.main)
	_body.add_child(core)
	var rim := MeshInstance3D.new()
	rim.mesh = Shapes.ring(data.radius * 0.95, data.radius * 1.35, 12)
	rim.material_override = Toon.flat(def.accent)
	_body.add_child(rim)
	var tail := MeshInstance3D.new()
	tail.mesh = Shapes.crescent(data.radius * 2.2, data.radius * 0.9, 110.0)
	tail.material_override = Toon.flat(Color(def.main, 0.6))
	tail.position.z = data.radius * 1.2
	add_child(tail)


func _process(_delta: float) -> void:
	_body.rotation.y = Stepped.drawing() * 0.8
	_body.rotation.z = 0.25 * sin(Stepped.drawing() * 1.3)
