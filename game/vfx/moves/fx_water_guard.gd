class_name FxWaterGuard
extends Node3D
## The Tidewright's guard: a ring of water turning in front of them, tilted
## the way the hands turn it. It closes when the guard goes up and lets go
## when it drops.

const POINTS: int = 22

var _ring: MeshInstance3D
var _inner: MeshInstance3D
var _born: int = 0
var _leaving: int = -1
var _picture: int = -1


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_born = Stepped.tick()
	position = Vector3(0, 1.08, -0.62)
	_ring = WaterFx.body(2, 5.0)
	add_child(_ring)
	_inner = WaterFx.body(5, 7.0)
	add_child(_inner)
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
	var closed: float = Stepped.along([0.45, 0.80, 0.90], Stepped.age(_born))
	var turn: float = -_picture * 0.42
	_hoop(_ring, 0.66 + 0.25 * gone, 0.17, turn, closed, 0.0)
	_hoop(_inner, 0.47 + 0.30 * gone, 0.09, -turn * 1.3 + 2.0, closed * 0.62, 0.10)
	WaterFx.wear(_ring, gone)
	WaterFx.wear(_inner, gone)


func _hoop(mi: MeshInstance3D, far: float, thick: float, turn: float, share: float, bulge: float) -> void:
	var line := PackedVector3Array()
	for i: int in POINTS:
		var a: float = turn + TAU * share * i / (POINTS - 1)
		var r: float = far * (1.0 + 0.05 * sin(a * 3.0 + turn))
		line.append(Vector3(cos(a) * r, sin(a) * r * 0.92, -bulge - 0.12 * sin(a + 0.6)))
	Bodies.along(mi, line, WaterFx.ribbon_radii(POINTS, thick, 0.35), WaterFx.tip_foam(POINTS), 1.0, Vector3.BACK)
