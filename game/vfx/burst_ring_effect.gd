extends SwingEffect
## The shared placeholder signature: a ring in the trade's colours bursting
## outward from the fighter, with a second ring chasing it at chest height.
## Each ring sits on an edge of the trade's shadow colour.

var _rings: Array[MeshInstance3D] = []


func _build() -> void:
	drawings = 4
	# Built at radius 1 and scaled out. Floor ring, its core, then the chaser.
	_rings.append(flat_part(Shapes.ring(0.74, 1.03, 44), element.shadow, Vector3(0, 0.1, 0)))
	_rings.append(flat_part(Shapes.ring(0.78, 1.0, 44), element.main, Vector3(0, 0.115, 0)))
	_rings.append(flat_part(Shapes.ring(0.85, 0.94, 44), element.accent, Vector3(0, 0.13, 0)))
	_rings.append(flat_part(Shapes.ring(0.5, 0.67, 40), element.shadow, Vector3(0, 1.0, 0)))
	_rings.append(flat_part(Shapes.ring(0.53, 0.64, 40), element.accent, Vector3(0, 1.015, 0)))


func _show(age: float) -> void:
	var r: float = data.reach * Stepped.along([0.35, 0.7, 1.0, 1.1], age)
	for i: int in _rings.size():
		_rings[i].scale = Vector3(r, 1, r) * (1.0 if i < 3 else 0.8)
		_rings[i].visible = age < 3 or i < 2
