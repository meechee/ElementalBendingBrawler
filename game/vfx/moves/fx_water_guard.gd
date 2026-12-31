class_name FxWaterGuard
extends Node3D
## The Tidewright's guard: a whirl of water as big as they are, two arms that
## turn about the middle of them, one after the other. The rim runs right
## round their body and the arms draw in to a point in front of the hands, so
## it is a bowl and not a wall, and they can be seen through it. It winds in
## when the guard goes up and flies apart when it drops.

const POINTS: int = 24
## How far out the rim is and the inner end, how far the inner end stands in
## front of the rim, and how far round each arm goes, metres and turns.
const RIM: float = 1.06
const EYE: float = 0.34
const DEEP: float = 0.62
const TURNS: Array[float] = [1.05, 0.72, 0.60]
const THICK: Array[float] = [0.25, 0.17, 0.08]
const SPEED: float = 8.5

var _arms: Array[MeshInstance3D] = []
var _born: int = 0
var _leaving: int = -1
var _picture: float = -1.0


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_born = Stepped.tick()
	# Ahead of the lead palm, so that from the side it does not pass in
	# front of their face.
	position = Vector3(0, 1.02, -0.60)
	rotation.x = 0.16
	for i: int in TURNS.size():
		var mi: MeshInstance3D = WaterFx.body(2 + i * 9, 5.0 + i * 2.0)
		add_child(mi)
		_arms.append(mi)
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
		gone = Stepped.age(_leaving) / 3.0
		if gone >= 1.0 or gone < 0.0:
			queue_free()
			return
	var closed: float = Stepped.along([0.45, 0.85, 1.0], Stepped.age(_born))
	var there: float = Stepped.opens(_born)
	var turn: float = -Stepped.since(_born) * Sim.DT * SPEED
	for i: int in _arms.size():
		var line := PackedVector3Array()
		for k: int in POINTS:
			var u: float = float(k) / (POINTS - 1)
			var a: float = turn + [0.0, PI, PI * 0.5][i] + TAU * TURNS[i] * closed * there * u
			# It keeps to the rim at first and then draws in.
			var draws_in: float = smoothstep(0.35, 1.0, u)
			var r: float = lerpf(RIM, EYE, draws_in) * lerpf(1.25, 1.0, closed) * (1.0 + 0.55 * gone) * (1.0 + 0.04 * sin(a * 3.0 - turn * 2.0))
			line.append(Vector3(cos(a) * r, sin(a) * r * 0.94, -DEEP * draws_in - 0.16 * sin(a * 2.0 + turn)))
		Bodies.along(_arms[i], line, WaterFx.ribbon_radii(POINTS, THICK[i] * there * (1.0 - 0.3 * gone), 0.28), WaterFx.tip_foam(POINTS), 1.0, Vector3.BACK)
		WaterFx.wear(_arms[i], gone)
