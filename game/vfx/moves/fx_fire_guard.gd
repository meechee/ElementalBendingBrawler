class_name FxFireGuard
extends Node3D
## The Emberwright's guard: a flame held upright on each forearm, leaning in
## to a point in front of the face, and a low third one between them. They
## burn while the guard is up; what is in the air goes out by itself.

const ROOTS: Array[Vector3] = [Vector3(-0.42, 0.72, -0.55), Vector3(0.42, 0.72, -0.55), Vector3(0.0, 0.62, -0.72)]
const LEANS: Array[float] = [0.9, -0.9, 0.0]
const THICK: Array[float] = [0.34, 0.34, 0.26]
const TALL: Array[float] = [3.6, 3.4, 2.2]

var _leaving: int = -1
var _last: int = -1


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


func leave() -> void:
	if _leaving < 0:
		_leaving = Stepped.tick()


func _process(_delta: float) -> void:
	if _leaving >= 0:
		queue_free()
		return
	var who := get_parent() as Fighter
	if who == null or Stepped.tick() == _last:
		return
	_last = Stepped.tick()
	var fire: FlameField = FlameField.of(who)
	for i: int in ROOTS.size():
		if (_last + i) % 2 == 0:
			var off: float = DrawnFx.rnd(_last, i) - 0.5
			fire.lick(global_transform * (ROOTS[i] + Vector3(off * 0.12, 0, 0)), global_basis * Vector3(LEANS[i] + off, TALL[i], -0.2),
				THICK[i] * lerpf(0.8, 1.1, DrawnFx.rnd(_last, i + 9)), 0.30, 0.9, 1.0, 2.5, 3.0)
