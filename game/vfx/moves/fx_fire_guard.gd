class_name FxFireGuard
extends Node3D
## The Emberwright's guard: a flame held upright on each fist, leaning in to
## a point in front of the face, and a low third one between them. They go
## up when the guard does and out when it drops.

const ROOTS: Array[Vector3] = [Vector3(-0.42, 0.72, -0.55), Vector3(0.42, 0.72, -0.55), Vector3(0.0, 0.62, -0.72)]
const TIPS: Array[Vector3] = [Vector3(-0.12, 1.98, -0.72), Vector3(0.14, 1.90, -0.70), Vector3(0.02, 1.45, -0.86)]
const THICK: Array[float] = [0.34, 0.34, 0.30]

var _flames: Array[MeshInstance3D] = []
var _halo: MeshInstance3D
var _born: int = 0
var _leaving: int = -1
var _picture: float = -1.0


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_born = Stepped.tick()
	for i: int in ROOTS.size():
		var f: MeshInstance3D = FireFx.body(i * 9 + 2, 4.5, 0.7, 1.5)
		add_child(f)
		_flames.append(f)
	_halo = FireFx.halo(2.0, 0.26)
	_halo.position = Vector3(0, 1.2, -0.6)
	add_child(_halo)
	_draw()


func leave() -> void:
	if _leaving < 0:
		_leaving = Stepped.tick()


func _process(_delta: float) -> void:
	if Stepped.picture() != _picture:
		_draw()


func _draw() -> void:
	_picture = Stepped.picture()
	var gone: float = 0.0
	if _leaving >= 0:
		gone = Stepped.age(_leaving) / 2.0
		if gone >= 1.0 or gone < 0.0:
			queue_free()
			return
	var up: float = Stepped.along([0.45, 0.95, 1.08, 1.0], Stepped.age(_born))
	for i: int in _flames.size():
		var sway: float = sin(_picture * 0.8 + i * 2.3) * 0.07
		var root: Vector3 = ROOTS[i] + Vector3(0, 0.5 * gone, 0)
		FireFx.throw(_flames[i], root, ROOTS[i].lerp(TIPS[i], up) + Vector3(sway, 0.35 * gone, 0), THICK[i], 0.0, Vector3(sway * 1.5, 0, 0.05), 0.55, 0.75, 0.9)
		FireFx.wear(_flames[i], gone)
	(_halo.material_override as ShaderMaterial).set_shader_parameter(&"strength", 0.26 * (1.0 - gone))
