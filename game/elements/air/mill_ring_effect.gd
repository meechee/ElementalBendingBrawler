extends SwingEffect
## Mill Turn: a flat ring of wind that opens out to the move's full reach,
## with thin curved streaks turning inside it.

var _ring: MeshInstance3D
var _inner: MeshInstance3D
var _streaks: Array[MeshInstance3D] = []


func _build() -> void:
	drawings = 3
	_ring = flat_part(Shapes.ring(0.9, 1.0, 36), element.accent, Vector3(0, 0.95, 0))
	_inner = flat_part(Shapes.ring(0.78, 0.83, 36), Color(element.main, 0.9), Vector3(0, 0.9, 0))
	for i: int in 4:
		var streak: MeshInstance3D = flat_part(Shapes.crescent(1.0, 0.09, 70.0), Color(element.accent, 0.9),
			Vector3(0, 1.0 + i * 0.12, 0))
		_streaks.append(streak)


func _show(age: int) -> void:
	var r: float = data.reach * [0.45, 0.8, 1.0][age]
	_ring.scale = Vector3(r, 1, r)
	_inner.scale = Vector3(r, 1, r)
	_inner.visible = age < 2
	for i: int in _streaks.size():
		_streaks[i].scale = Vector3.ONE * r * (0.55 + i * 0.1)
		_streaks[i].rotation.y = i * PI * 0.5 + age * 1.1
