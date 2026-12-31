extends SwingEffect
## The shared placeholder signature: a ring in the trade's colours bursting
## outward from the fighter, with a second ring chasing it.

var _rings: Array[MeshInstance3D] = []


func _build() -> void:
	drawings = 4
	_rings.append(flat_part(Shapes.ring(0.8, 1.0, 40), element.main, Vector3(0, 0.12, 0)))
	_rings.append(flat_part(Shapes.ring(0.86, 0.95, 40), element.accent, Vector3(0, 0.14, 0)))
	_rings.append(flat_part(Shapes.ring(0.55, 0.62, 40), Color(element.accent, 0.9), Vector3(0, 1.0, 0)))


func _show(age: int) -> void:
	var r: float = data.reach * [0.35, 0.7, 1.0, 1.1][age]
	for i: int in _rings.size():
		_rings[i].scale = Vector3(r, 1, r) * (1.0 if i < 2 else 0.8)
		_rings[i].visible = age < 3 or i == 0
