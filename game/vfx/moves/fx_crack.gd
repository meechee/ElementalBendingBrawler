class_name FxCrack
extends DrawnFx
## The floor splitting under a stamp: forked straight cracks that run out in
## two drawings, stay a while, and close. A few chips jump out of it.

var size: float = 1.0
var seed_value: int = 0
var element: ElementDef
var _crack: MeshInstance3D
var _chips: Array[Node3D] = []
var _chip_dirs: Array[Vector3] = []


static func make(crack_size: float, seed_number: int, def: ElementDef) -> FxCrack:
	var c := FxCrack.new()
	c.size = crack_size
	c.seed_value = seed_number
	c.element = def
	return c


func _build() -> void:
	drawings = 12
	_crack = flat(null, EarthFx.CRACK, Vector3(0, 0.025, 0))
	var count: int = 3 + int(size * 2.0)
	for i: int in count:
		var chip: Node3D = EarthFx.stone(0.05 + 0.05 * rnd(seed_value, i + 50) * size, seed_value + i, Vector3(1, 0.7, 1.2), element)
		add_child(chip)
		_chips.append(chip)
		var a: float = TAU * rnd(seed_value, i + 70)
		_chip_dirs.append(Vector3(cos(a), 1.6 + rnd(seed_value, i + 90), sin(a)))


func _draw_age(age: int) -> void:
	var grow: float = [0.55, 1.0][mini(age, 1)]
	var width: float = 0.075 * size * ([1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 0.8, 0.6, 0.4, 0.2][age])
	_crack.mesh = FxShapes.crack(seed_value, 0.9 * size, grow, 5 + int(size * 2.0), width)
	# Chips fly on a stepped arc and are gone after four drawings.
	var t: float = float(age + 1) * 5.0 / 60.0
	for i: int in _chips.size():
		var chip: Node3D = _chips[i]
		chip.visible = age < 4
		var d: Vector3 = _chip_dirs[i]
		chip.position = Vector3(d.x * 1.6 * size * t, maxf(0.04, d.y * 1.5 * t - 9.0 * t * t), d.z * 1.6 * size * t)
		chip.rotation = Vector3(age * 1.3 + i, age * 0.9, i)
