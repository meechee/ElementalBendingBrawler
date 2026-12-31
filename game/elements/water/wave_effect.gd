extends Node3D
## Sluice Gate: a waist-high swell with a lip that curls over in front,
## rolling across the floor. It rises out of the floor as it leaves the
## hands and throws up spray at both ends. It is the body of the shot, so it
## is centred at chest height and hangs down to the floor from there.

const ACROSS: int = 13
## Up the back of the swell, over the crest and down the inside of the lip:
## how far forward (-Z) and how high each row is, in crest heights.
const SHAPE: Array[Vector2] = [
	Vector2(0.72, 0.32), Vector2(0.80, 0.50), Vector2(0.74, 0.72), Vector2(0.52, 0.90), Vector2(0.24, 1.0),
	Vector2(-0.04, 0.99), Vector2(-0.34, 0.84), Vector2(-0.68, 0.58), Vector2(-1.06, 0.30), Vector2(-1.50, 0.02),
]
const FOAM: Array[float] = [0.95, 0.85, 0.62, 0.42, 0.22, 0.05, 0.0, 0.0, 0.10, 0.90]
const TALL: float = 1.12
## How unevenly the back of it runs out on the floor, metres.
const HEM: Array[float] = [0.0, 0.30, 0.10, 0.42, 0.16]

var _half: float = 0.85
var _born: int = 0
var _body: MeshInstance3D
var _inside: MeshInstance3D
var _wake: MeshInstance3D
var _spray: Array[MeshInstance3D] = []
var _picture: int = -1


func setup(_def: ElementDef, data: MoveData) -> void:
	_half = data.radius * 1.12
	_body = WaterFx.body(3, 6.5)
	add_child(_body)
	_inside = WaterFx.body(8, 6.5)
	add_child(_inside)
	# What it leaves behind on the floor: long foam lines.
	var lines: Array[Dictionary] = []
	for i: int in 6:
		var x: float = lerpf(-_half, _half, (i + 0.5) / 6.0) * 1.02
		var from: float = 1.2 + 0.5 * DrawnFx.rnd(i, 4)
		lines.append({"points": PackedVector3Array([Vector3(x, 0, from), Vector3(x * 1.06, 0, from + 0.9), Vector3(x * 0.98, 0, from + 1.5 + DrawnFx.rnd(i, 9))]),
			"width": 0.10 + 0.10 * DrawnFx.rnd(i, 2), "shape": Vector3(0.8, 1.0, 0.0)})
	_wake = Paint.node(Paint.many(lines), Paint.stroke(WaterFx.FILM, 5, {&"lie_flat": 1.0, &"dry_from": 0.3, &"ragged": 0.6, &"bristles": 5.0}))
	_wake.position.y = 0.035 - Fighter.CHEST
	add_child(_wake)
	for side: int in 2:
		var x: float = 1.0 if side == 0 else -1.0
		var spray: MeshInstance3D = Paint.node(Paint.splash(side + 1, 9, 0.62, 0.10, Vector3(x * 0.7, 0.9, 0.4), 60.0, 0.15),
			Paint.stroke(WaterFx.SPRAY, side + 3, {&"dry_from": 0.65, &"ragged": 0.35, &"bristles": 4.0}))
		spray.position = Vector3(x * _half * 0.92, 0.5 - Fighter.CHEST, 0.1)
		add_child(spray)
		_spray.append(spray)


func _ready() -> void:
	_born = Stepped.tick()
	_draw()


func _process(_delta: float) -> void:
	if Stepped.picture() != _picture:
		_draw()


func _draw() -> void:
	_picture = Stepped.picture()
	var age: float = Stepped.age(_born)
	var high: float = TALL * Stepped.along([0.40, 0.92, 1.06, 1.0], age)
	# It starts in front of the feet and not round them, and its back runs out
	# behind it as it gets under way.
	var ahead: float = Stepped.along([-1.0, -0.45, 0.0], age)
	var back: float = Stepped.along([0.25, 0.55, 0.85, 1.0], age)
	for part: Node3D in [_body, _inside]:
		part.position.z = ahead
	var rows: Array[PackedVector3Array] = []
	for r: int in SHAPE.size():
		var row := PackedVector3Array()
		for k: int in ACROSS:
			var u: float = float(k) / (ACROSS - 1) * 2.0 - 1.0
			# Lower and later towards the ends, and never quite even.
			var tall: float = high * (1.0 - 0.55 * pow(absf(u), 2.6)) * (1.0 + 0.07 * sin(k * 1.7 + _picture * 0.9))
			var behind: float = 0.42 * u * u
			row.append(Vector3(u * _half * (1.0 + 0.05 * SHAPE[r].y), SHAPE[r].y * tall - Fighter.CHEST,
				(-SHAPE[r].x * tall * 0.78 + behind) * (back if SHAPE[r].x < 0.0 else 1.0) + (HEM[k % HEM.size()] * back if r == SHAPE.size() - 1 else 0.0)))
		rows.append(row)
	var foam := PackedFloat32Array(FOAM)
	_body.mesh = Bodies.sheet(rows, foam, 0.55)
	# The hollow under the lip, so it is a wave and not a wall.
	var hollow: Array[PackedVector3Array] = []
	for shape: Vector2 in [Vector2(0.74, 0.34), Vector2(0.44, 0.62), Vector2(0.10, 0.60), Vector2(-0.02, 0.30), Vector2(0.10, 0.02)]:
		var row := PackedVector3Array()
		for k: int in ACROSS:
			var u: float = float(k) / (ACROSS - 1) * 2.0 - 1.0
			var tall: float = high * (1.0 - 0.55 * pow(absf(u), 2.6))
			row.append(Vector3(u * _half * 0.98, shape.y * tall - Fighter.CHEST, -shape.x * tall * 0.78 + 0.42 * u * u))
		hollow.append(row)
	_inside.mesh = Bodies.sheet(hollow, PackedFloat32Array([0.5, 0.0, 0.0, 0.0, 0.55]))
	for i: int in _spray.size():
		_spray[i].scale = Vector3.ONE * (0.75 + 0.35 * DrawnFx.rnd(_picture, i))
		_spray[i].position.z = 0.1 + ahead
		_spray[i].rotation.y = 0.5 * (DrawnFx.rnd(_picture, i + 5) - 0.5)
	_wake.visible = age > 1.0
