class_name DustRing
extends Node3D
## The dust a stamp, a dash or a fall throws off the floor: a ring of small
## drawn puffs that steps outward for five drawings and thins, over one thin
## line on the ground where the shock ran. Flat shapes only. Each puff is
## drawn again on every drawing, so it boils the way drawn smoke does.

const LIFE: int = 5
## How far out the ring is on each drawing, and how big its puffs are.
const OUT: Array[float] = [0.40, 0.68, 0.86, 0.96, 1.0]
const PUFF: Array[float] = [0.70, 1.0, 0.92, 0.66, 0.36]
const RISE: Array[float] = [0.0, 0.05, 0.11, 0.18, 0.24]
const PALE := Color(0.96, 0.93, 0.83)

var _born: int = 0
var _shown: int = -1
var _size: float = 1.0
var _seed: int = 0
var _line: MeshInstance3D
var _puffs: Array[MeshInstance3D] = []
var _dirs: Array[Vector3] = []


static func make(at: Vector3, size: float, colour: Color) -> DustRing:
	var d := DustRing.new()
	d.position = Vector3(at.x, 0.03, at.z)
	d._size = size
	d._seed = int(absf(at.x) * 131.0 + absf(at.z) * 71.0 + size * 17.0)
	# Dust is paler than the ground it left. Drawn in the ground's own
	# colour it reads as a stain, not as something in the air.
	var lit: Color = colour.lerp(PALE, 0.62)
	var shade: Color = Color.from_hsv(lit.h, minf(1.0, lit.s * 1.35 + 0.03), lit.v * 0.84)
	d._line = d._part(Shapes.ring(0.93, 1.0, 32), shade, false)
	var count: int = clampi(roundi(size * 4.2), 5, 14)
	for i: int in count:
		var a: float = TAU * (i + DrawnFx.rnd(d._seed, i) * 0.7) / count
		d._dirs.append(Vector3(cos(a), 0.0, sin(a)))
		d._puffs.append(d._part(null, shade, true))
		d._puffs.append(d._part(null, lit, true))
	return d


func _part(mesh: Mesh, colour: Color, faces_camera: bool) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	var mat: StandardMaterial3D = Toon.flat(colour)
	if faces_camera:
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		mat.billboard_keep_scale = true
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


func _ready() -> void:
	_born = Stepped.drawing()
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_show(0)


func _process(_delta: float) -> void:
	var age: int = Stepped.drawing() - _born
	if age >= LIFE or age < 0:
		queue_free()
		return
	if age != _shown:
		_show(age)


func _show(age: int) -> void:
	_shown = age
	var reach: float = _size * OUT[age]
	_line.visible = age < 3
	_line.scale = Vector3.ONE * reach
	# More puffs for a bigger ring, never much bigger ones.
	var puff_size: float = (0.34 + 0.16 * minf(_size, 1.5)) * PUFF[age]
	for i: int in _dirs.size():
		# Uneven on purpose: a perfect circle of puffs looks stamped on.
		var wobble: float = 0.88 + 0.24 * DrawnFx.rnd(_seed + i, 3)
		var at: Vector3 = _dirs[i] * reach * wobble + Vector3(0, 0.10 + RISE[age] * (0.6 + 0.8 * DrawnFx.rnd(_seed + i, 5)), 0)
		var drawn: ArrayMesh = FxShapes.puff(_seed + i * 13 + age * 101, 5, 0.34)
		for k: int in 2:
			var mi: MeshInstance3D = _puffs[i * 2 + k]
			mi.mesh = drawn
			# The darker copy sits a little low and outside, as the puff's underside.
			mi.position = at + (Vector3(0, -0.04, 0) + _dirs[i] * 0.03 if k == 0 else Vector3.ZERO)
			mi.scale = Vector3.ONE * puff_size * (1.1 if k == 0 else 1.0)
