extends SwingEffect
## Kiln Door: a door of flame thrown open in front of the fighter, standing
## chest high for three drawings. A curved wall with pointed crests, a paler
## peach-white core low inside it, licks of flame along its top, and a scorch
## on the floor beneath. It stands upright so it reads from behind the
## fighter, where a flat crescent would be a thin line.

const TEETH: int = 7

var _radius: float = 2.0
var _wall: MeshInstance3D
var _core: MeshInstance3D
var _teeth: Array[MeshInstance3D] = []


func _build() -> void:
	drawings = 3
	_radius = data.reach * 0.8
	# Shapes.crescent and Shapes.arc_wall both curve round -Z, which is the
	# way the fighter faces: no turning needed.
	flat_part(Shapes.crescent(_radius, 0.55, data.arc_degrees), Color(element.shadow, 0.8), Vector3(0, 0.03, 0))
	_wall = flat_part(null, element.main)
	_core = flat_part(null, element.accent)
	for i: int in TEETH:
		_teeth.append(flat_part(null, element.main))


func _show(age: float) -> void:
	var height: float = Stepped.along([1.05, 1.4, 1.15], age)
	_wall.mesh = Shapes.arc_wall(_radius, height, data.arc_degrees, Stepped.along([0.3, 0.45, 0.28], age))
	_core.mesh = Shapes.arc_wall(_radius * 0.97, height * 0.34, data.arc_degrees * 0.8, 0.1)
	_core.visible = age < 2
	var half: float = deg_to_rad(data.arc_degrees) * 0.5
	for i: int in TEETH:
		var u: float = (float(i) + 0.5) / TEETH
		var a: float = lerpf(-half, half, u)
		var k: float = float(hash([i, age]) % 100) / 100.0
		var tooth: MeshInstance3D = _teeth[i]
		tooth.mesh = Shapes.tongue(0.45 + k * 0.6, 0.34 + k * 0.2, (k - 0.5) * 0.3)
		# Standing on the wall's crest, flat side along the wall, point up.
		var crest: float = height * (0.35 + 0.65 * sin(u * PI)) - 0.18
		tooth.position = Vector3(sin(a) * _radius, crest, -cos(a) * _radius)
		tooth.rotation = Vector3(PI * 0.5, -a, 0)
		tooth.visible = (i + int(age)) % 4 != 0
