extends SwingEffect
## Bellows Combo: a flat jet of flame off the fist. Pointed, with a paler
## core, and it flickers: a new shape each drawing.

var _outer: Array[MeshInstance3D] = []
var _core: Array[MeshInstance3D] = []


func _build() -> void:
	drawings = 2
	# Two crossed blades, one flat and one upright, so the jet has a shape
	# from any side.
	for upright: bool in [false, true]:
		var o: MeshInstance3D = flat_part(null, element.main, Vector3(0.2, Fighter.CHEST, -0.4))
		var c: MeshInstance3D = flat_part(null, element.accent, Vector3(0.2, Fighter.CHEST, -0.42))
		if upright:
			o.rotation.z = PI * 0.5
			c.rotation.z = PI * 0.5
		else:
			c.position.y += 0.01
		_outer.append(o)
		_core.append(c)


func _show(age: int) -> void:
	var length: float = (data.reach - 0.4) * [1.0, 0.72][age]
	var lean: float = [0.12, -0.2][age]
	for i: int in _outer.size():
		_outer[i].mesh = Shapes.tongue(length, [0.5, 0.36][age], lean)
		_core[i].mesh = Shapes.tongue(length * 0.62, [0.22, 0.14][age], lean * 0.5)
