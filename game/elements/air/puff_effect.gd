extends SwingEffect
## Threading Palms: a short puff of air off an open palm. Thin crescents,
## pale, gone in two drawings.

var _arcs: Array[MeshInstance3D] = []


func _build() -> void:
	drawings = 2
	for i: int in 3:
		var arc: MeshInstance3D = flat_part(
			Shapes.crescent(0.42 + i * 0.28, 0.1 - i * 0.02, 120.0 - i * 12.0),
			element.accent if i != 1 else element.main,
			Vector3(0, Fighter.CHEST, -0.55 - i * 0.42))
		# Tipped up at the far edge, so it shows from behind the fighter.
		arc.rotation = Vector3(0.5, PI, 0.0)
		_arcs.append(arc)


func _show(age: int) -> void:
	for i: int in _arcs.size():
		var arc: MeshInstance3D = _arcs[i]
		arc.visible = age == 0 or i > 0
		arc.scale = Vector3.ONE * (1.0 + age * 0.35)
		arc.position.z = -0.55 - i * 0.42 - age * 0.3
		arc.rotation.z = (0.25 if i % 2 == 0 else -0.25) * (age + 1)
