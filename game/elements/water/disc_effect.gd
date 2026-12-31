extends Node3D
## Skipping Stones: a flat disc of frosted water, spinning, with the blue
## showing through the middle and two ribbons that peel off its sides and
## wind round each other behind it.

const POINTS: int = 10
const LONG: float = 1.9
## Corners of the disc, which is seen large as it leaves the hand.
const SIDES: int = 56
## From the middle of the top round the edge to the middle below, as shares of
## the radius, and how much foam there is on each.
const RINGS: Array[Vector2] = [
	Vector2(0.02, 0.130), Vector2(0.30, 0.128), Vector2(0.55, 0.120), Vector2(0.72, 0.105), Vector2(0.86, 0.080), Vector2(0.95, 0.045),
	Vector2(1.0, 0.0), Vector2(0.95, -0.045), Vector2(0.86, -0.078), Vector2(0.55, -0.110), Vector2(0.02, -0.120),
]
const FOAM: PackedFloat32Array = [0.30, 0.18, 0.10, 0.24, 0.45, 0.70, 0.90, 0.55, 0.20, 0.06, 0.0]

## The disc and the strokes on it, cut once for each radius.
static var _cut: Dictionary[float, Array] = {}

var _disc: MeshInstance3D
var _rim: MeshInstance3D
var _tails: Array[MeshInstance3D] = []
var _radius: float = 0.4
var _picture: float = -1.0
var _born: int = 0


func setup(_def: ElementDef, data: MoveData) -> void:
	_radius = data.radius
	_disc = WaterFx.body(4, 0.0)
	if not _cut.has(_radius):
		_cut[_radius] = [_lens(_radius), Paint.many([
			{"points": Paint.arc(_radius * 0.62, 20, 130), "width": 0.07, "shape": Vector3(0.2, 1.0, 0.0)},
			{"points": Paint.arc(_radius * 0.62, 200, 130), "width": 0.07, "shape": Vector3(0.2, 1.0, 0.0)},
		] as Array[Dictionary])]
	_disc.mesh = _cut[_radius][0]
	add_child(_disc)
	_rim = Paint.node(_cut[_radius][1], Paint.stroke([WaterFx.FOAM, Color.WHITE, WaterFx.LIGHT.lerp(WaterFx.FOAM, 0.4)] as Array[Color], 3, {&"lie_flat": 1.0, &"ragged": 0.3}))
	_rim.position.y = _radius * 0.15
	_disc.add_child(_rim)
	for i: int in 2:
		var tail: MeshInstance3D = WaterFx.body(9 + i * 7, 8.0)
		add_child(tail)
		_tails.append(tail)


static func _lens(radius: float) -> ArrayMesh:
	var rows: Array[PackedVector3Array] = []
	for ring: Vector2 in RINGS:
		var row := PackedVector3Array()
		for i: int in SIDES + 1:
			var a: float = TAU * i / SIDES
			row.append(Vector3(cos(a) * ring.x, ring.y, sin(a) * ring.x) * radius)
		rows.append(row)
	return Bodies.sheet(rows, FOAM)


func _ready() -> void:
	_born = Stepped.tick()


func _process(_delta: float) -> void:
	if Stepped.picture() == _picture:
		return
	_picture = Stepped.picture()
	_disc.rotation = Vector3(0.10 * sin(_picture * 1.1), _picture * 0.85, 0.12 * cos(_picture * 0.9))
	# There are none yet as it leaves the hand.
	var long: float = LONG * clampf(0.05 + Stepped.age(_born) * 0.40, 0.0, 1.0)
	for i: int in _tails.size():
		var line := PackedVector3Array()
		for k: int in POINTS:
			var u: float = float(k) / (POINTS - 1)
			var a: float = PI * i + u * 5.2 - _picture * 0.7 * u
			line.append(Vector3(cos(a), sin(a) * 0.55, 0.0) * _radius * lerpf(0.92, 0.45, u) + Vector3(0, 0, 0.05 + long * u))
		Bodies.along(_tails[i], line, WaterFx.ribbon_radii(POINTS, 0.14, 0.2), WaterFx.tip_foam(POINTS, 0.2, 0.6))
