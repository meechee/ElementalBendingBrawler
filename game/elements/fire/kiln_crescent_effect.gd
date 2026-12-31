extends SwingEffect
## Kiln Door: a crescent of flame left hanging in the air for three drawings.
## Pointed teeth along its outer edge change with every drawing.

var _band: MeshInstance3D
var _core: MeshInstance3D
var _teeth: Array[MeshInstance3D] = []


func _build() -> void:
	drawings = 3
	var radius: float = data.reach * 0.8
	_band = flat_part(Shapes.crescent(radius, 0.55, data.arc_degrees), element.main, Vector3(0, Fighter.CHEST, 0))
	_core = flat_part(Shapes.crescent(radius * 0.97, 0.2, data.arc_degrees * 0.8), element.accent,
		Vector3(0, Fighter.CHEST + 0.01, 0))
	for part: MeshInstance3D in [_band, _core]:
		# Shapes.crescent opens towards +Z; turn it to face forward and tip the
		# far edge up, so it shows from behind the fighter.
		part.rotation = Vector3(0.35, PI, 0)
	var half: float = deg_to_rad(data.arc_degrees) * 0.5
	for i: int in 7:
		var a: float = lerpf(-half, half, float(i) / 6.0) * 0.85
		var tooth: MeshInstance3D = flat_part(Shapes.tongue(0.55, 0.3), element.main)
		tooth.position = Vector3(sin(a) * radius, Fighter.CHEST + cos(a) * radius * 0.36, -cos(a) * radius)
		tooth.rotation = Vector3(0.35, -a, 0)
		_teeth.append(tooth)


func _show(age: int) -> void:
	var s: float = [0.92, 1.06, 0.98][age]
	_band.scale = Vector3.ONE * s
	_core.scale = Vector3.ONE * s
	_core.visible = age < 2
	for i: int in _teeth.size():
		var k: float = float(hash([i, age]) % 100) / 100.0
		_teeth[i].scale = Vector3(0.7 + k * 0.6, 1, 0.6 + k * 0.9)
		_teeth[i].visible = (i + age) % 3 != 0
