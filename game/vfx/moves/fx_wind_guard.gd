class_name FxWindGuard
extends Node3D
## The Galewright's guard: three open arcs of wind that keep turning round
## the front of them, each tipped its own way, like a vane hunting for the
## wind. They open when the guard goes up and are let go when it drops.

const SEATS: Array[Vector3] = [Vector3(0.92, 1.28, 0.30), Vector3(0.84, 1.00, -0.34), Vector3(0.98, 0.72, 0.16)]
const SWEEPS: Array[float] = [150.0, 170.0, 130.0]
const THICK: Array[float] = [0.17, 0.22, 0.15]
const POINTS: int = 14

var _arcs: Array[MeshInstance3D] = []
var _born: int = 0
var _leaving: int = -1
var _picture: int = -1


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_born = Stepped.tick()
	for i: int in SEATS.size():
		var mi: MeshInstance3D = WindFx.body(i * 17 + 3, 10.0, 0.20, 3.0)
		add_child(mi)
		_arcs.append(mi)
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
	var open: float = Stepped.along([0.5, 0.95, 1.06, 1.0], Stepped.age(_born))
	for i: int in SEATS.size():
		var seat: Vector3 = SEATS[i]
		var way: float = 1.0 if i % 2 == 0 else -1.0
		# It hunts from side to side in front of them and never goes behind.
		var middle: float = 34.0 * sin(_picture * 0.42 + i * 2.1)
		var sweep: float = SWEEPS[i] * open
		var points: PackedVector3Array = WindFx.arc(seat.x * open + 0.35 * gone, middle - way * sweep * 0.5, way * sweep, seat.y, 0.0)
		for k: int in points.size():
			points[k].y += seat.z * (float(k) / (POINTS - 1) - 0.5) * 1.3
		Bodies.along(_arcs[i], points, WindFx.taper(POINTS, THICK[i], 0.35), WindFx.thinning(POINTS, 0.45, 0.6), 0.6, Vector3.UP)
		WindFx.wear(_arcs[i], gone)
