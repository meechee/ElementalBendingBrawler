class_name FxWindGuard
extends Node3D
## The Galewright's guard: three open hoops of wind round the whole of them,
## each tipped its own way and turning, the way the rings of a gyroscope do.
## They open when the guard goes up and are let go when it drops.

## How far each is tipped, forward and to the side, in radians.
const TIPS: Array[Vector2] = [Vector2(0.30, 0.42), Vector2(-0.24, -0.50), Vector2(0.95, 0.10)]
const WIDE: Array[float] = [1.00, 1.08, 0.94]
const SWEEPS: Array[float] = [250.0, 215.0, 190.0]
const THICK: Array[float] = [0.34, 0.26, 0.20]
## Radians a second they turn.
const TURNS: Array[float] = [7.0, -5.5, 6.0]
const MIDDLE: float = 0.98
const POINTS: int = 20

var _arcs: Array[MeshInstance3D] = []
var _born: int = 0
var _leaving: int = -1
var _picture: float = -1.0


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_born = Stepped.tick()
	for i: int in TIPS.size():
		var mi: MeshInstance3D = WindFx.body(i * 17 + 3, 10.0, 0.42)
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
	var now: float = Stepped.since(_born) * Sim.DT
	var there: float = Stepped.opens(_born)
	for i: int in TIPS.size():
		var way: float = signf(TURNS[i])
		var points: PackedVector3Array = WindFx.arc(WIDE[i] * open + 0.45 * gone, rad_to_deg(-now * TURNS[i]) + 120.0 * i, way * SWEEPS[i] * open * there, 0.0, 0.0, 0.0, POINTS)
		var tip: Basis = Basis(Vector3.RIGHT, TIPS[i].x) * Basis(Vector3.BACK, TIPS[i].y)
		for k: int in points.size():
			points[k] = tip * points[k] + Vector3(0, MIDDLE, 0)
		Bodies.along(_arcs[i], points, WindFx.taper(POINTS, THICK[i] * there, 0.35), WindFx.thinning(POINTS, 0.45, 0.6))
		WindFx.wear(_arcs[i], gone)
		Bodies.keep_clear(_arcs[i], get_parent() as Fighter, 0.0, 0.34)
