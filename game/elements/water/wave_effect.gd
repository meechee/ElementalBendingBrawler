extends Node3D
## Sluice Gate: a waist-high swell rolling across the floor, high in the
## middle and running out to nothing at both ends, with a lip of white that
## curls over in front. Two long ropes of water peel off its ends and trail
## behind. It rises out of the floor as it leaves the hands. It is the body
## of the shot, so it is centred at chest height and hangs down from there.

const ACROSS: int = 17
## Up the back of the swell, over the crest and down the inside of the lip:
## how far forward and how high each row is, in crest heights.
const SHAPE: Array[Vector2] = [
	Vector2(0.86, 0.46), Vector2(0.88, 0.62), Vector2(0.76, 0.80), Vector2(0.52, 0.94), Vector2(0.24, 1.0),
	Vector2(-0.06, 0.94), Vector2(-0.38, 0.76), Vector2(-0.74, 0.48), Vector2(-1.16, 0.20), Vector2(-1.70, 0.0),
]
const FOAM: Array[float] = [0.95, 0.85, 0.55, 0.25, 0.05, 0.0, 0.0, 0.0, 0.0, 0.0]
const TALL: float = 1.25
const TRAILS: int = 4
const LONG: int = 14

var _half: float = 0.85
var _born: int = 0
var _body: MeshInstance3D
var _inside: MeshInstance3D
var _trails: Array[MeshInstance3D] = []
var _picture: int = -1


func setup(_def: ElementDef, data: MoveData) -> void:
	_half = data.radius * 1.35
	_body = WaterFx.body(3, 6.5)
	add_child(_body)
	_inside = WaterFx.body(8, 6.5)
	add_child(_inside)
	for i: int in TRAILS:
		var mi: MeshInstance3D = WaterFx.body(20 + i * 7, 8.0)
		add_child(mi)
		_trails.append(mi)


func _ready() -> void:
	_born = Stepped.tick()
	_draw()


func _process(_delta: float) -> void:
	if Stepped.picture() != _picture:
		_draw()


## How high it stands `u` of the way out to an end, -1 to 1.
static func swell(u: float) -> float:
	return pow(maxf(1.0 - u * u, 0.0), 0.62)


func _draw() -> void:
	_picture = Stepped.picture()
	var age: float = Stepped.age(_born)
	var high: float = TALL * Stepped.along([0.40, 0.92, 1.06, 1.0], age)
	# It starts in front of the feet and not round them, and its back runs out
	# behind it as it gets under way.
	var ahead: float = Stepped.along([-1.0, -0.45, 0.0], age)
	var back: float = Stepped.along([0.25, 0.55, 0.85, 1.0], age)
	for part: Node3D in [_body, _inside] + _trails:
		part.position.z = ahead
	_body.mesh = Bodies.sheet(_rows(SHAPE, high, back), PackedFloat32Array(FOAM))
	# The hollow under the lip, so it is a wave and not a wall.
	_inside.mesh = Bodies.sheet(_rows([Vector2(0.80, 0.48), Vector2(0.44, 0.70), Vector2(0.12, 0.62), Vector2(0.0, 0.30), Vector2(0.10, 0.0)], high * 0.98, back),
		PackedFloat32Array([0.5, 0.0, 0.0, 0.0, 0.35]))
	for i: int in TRAILS:
		var x: float = 1.0 if i % 2 == 0 else -1.0
		var outer: bool = i < 2
		var line := PackedVector3Array()
		for k: int in LONG:
			var u: float = float(k) / (LONG - 1)
			var from: float = 0.96 if outer else 0.42
			var wave: float = sin(u * 6.5 - _picture * 0.75 + i * 1.7)
			line.append(Vector3(x * (_half * from + (0.18 if outer else 0.10) * wave * (0.3 + u)),
				0.12 + (0.34 if outer else 0.22) * absf(sin(u * 4.4 - _picture * 0.5 + i)) * (1.0 - 0.6 * u) - Fighter.CHEST,
				lerpf(0.10 if outer else 0.9, (2.7 if outer else 2.3) * back + 0.4, u)))
		Bodies.along(_trails[i], line, WaterFx.ribbon_radii(LONG, 0.24 if outer else 0.13, 0.25), WaterFx.tip_foam(LONG, 0.25, 0.75))


func _rows(shape: Array[Vector2], high: float, back: float) -> Array[PackedVector3Array]:
	var rows: Array[PackedVector3Array] = []
	for at: Vector2 in shape:
		var row := PackedVector3Array()
		for k: int in ACROSS:
			var u: float = float(k) / (ACROSS - 1) * 2.0 - 1.0
			# Never quite even, and later towards the ends.
			var tall: float = high * swell(u) * (1.0 + 0.07 * sin(k * 1.1 + _picture * 0.9))
			row.append(Vector3(u * _half, at.y * tall - Fighter.CHEST,
				-at.x * tall * 0.72 * (back if at.x < 0.0 else 1.0) + 0.75 * u * u))
		rows.append(row)
	return rows
