extends Node3D
## The Galewright's bent reed: a thin open arc with a pollen-yellow edge.

var _arcs: Array[MeshInstance3D] = []


func setup(def: ElementDef, data: MoveData) -> void:
	for i: int in 3:
		var arc := MeshInstance3D.new()
		arc.mesh = Shapes.crescent(data.radius * (1.0 - i * 0.22), data.radius * (0.42 - i * 0.1), 160.0)
		arc.material_override = Toon.flat(def.accent if i == 1 else Color(def.main, 0.9 - i * 0.2))
		arc.position = Vector3(0, (i - 1) * 0.12, i * 0.28)
		arc.rotation.y = PI
		add_child(arc)
		_arcs.append(arc)


func _process(_delta: float) -> void:
	for i: int in _arcs.size():
		_arcs[i].rotation.z = 0.35 * sin(Stepped.drawing() * 1.7 + i)
