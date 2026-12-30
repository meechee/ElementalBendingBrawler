extends Node3D
## The Emberwright's spark: a pointed lick with a hollow yellow core.

var _body: Node3D


func setup(def: ElementDef, data: MoveData) -> void:
	_body = Node3D.new()
	add_child(_body)
	for i: int in 2:
		var cone := MeshInstance3D.new()
		var mesh := CylinderMesh.new()
		mesh.top_radius = 0.0
		mesh.bottom_radius = data.radius * (1.3 - i * 0.6)
		mesh.height = data.radius * (5.0 - i * 2.0)
		mesh.radial_segments = 5
		mesh.rings = 1
		cone.mesh = mesh
		cone.material_override = Toon.flat(def.main if i == 0 else def.accent)
		cone.rotation.x = -PI * 0.5
		cone.position.z = mesh.height * 0.25 - i * 0.2
		_body.add_child(cone)
	var light := OmniLight3D.new()
	light.light_color = def.main
	light.light_energy = 3.0
	light.omni_range = 4.0
	add_child(light)


func _process(_delta: float) -> void:
	var s: float = 1.0 + 0.25 * float(Stepped.drawing() % 2)
	_body.scale = Vector3(s, s, 1.0)
	_body.rotation.z = Stepped.drawing() * 1.1
