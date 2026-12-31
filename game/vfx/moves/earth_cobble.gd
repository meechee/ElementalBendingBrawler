extends Node3D
## Mason's Three: a cobble sent off a short bridge hand. It tumbles on the
## drawing clock and drags straight grit lines; each line is two crossed
## blades, so it shows from the side and from above.
##
## Two things here are the picture and not the rule, so that the player can
## see the throw from a camera behind and above the thrower. The cobble is
## drawn larger than the move's hit radius. And it leaves from the side of
## the body it was struck on, outside the shoulder, and closes on the line
## the shot really flies; drawn on the true line it would spend most of its
## short flight hidden behind the thrower's own back.

## Radius of the drawn cobble, in metres.
const SIZE: float = 0.24
## How far to the side of the true line a cobble starts, and how high its
## flight arcs above that line.
const SIDE: float = 0.46
const LOB: float = 0.22

var _def: ElementDef
var _reach: float = 2.5
var _from := Vector3.INF
var _flights: Array[Node3D] = []
var _sides: Array[float] = []
var _stones: Array[Node3D] = []
var _lines: Array[Node3D] = []


func setup(def: ElementDef, data: MoveData) -> void:
	_def = def
	_reach = maxf(data.reach, 0.5)


func _ready() -> void:
	# The string goes lead hand, rear hand, both: left, right, one each side.
	match _string():
		1:
			_add_flight(1.0, SIZE)
		2:
			_add_flight(-1.0, SIZE * 0.86)
			_add_flight(1.0, SIZE * 0.86)
		_:
			_add_flight(-1.0, SIZE)
	_place(0.0)


## Where a drawn cobble sits relative to the true shot, `u` of the way along
## its reach. +X is the thrower's right, the shot flies towards -Z.
static func offset(u: float, side: float) -> Vector3:
	var s: float = clampf(u, 0.0, 1.0)
	return Vector3(side * SIDE * (1.0 - s * s), LOB * sin(PI * s), 0.0)


func _add_flight(side: float, size: float) -> void:
	var flight := Node3D.new()
	add_child(flight)
	_flights.append(flight)
	_sides.append(side)
	var stone: Node3D = EarthFx.stone(size, randi(), Vector3(1, 0.82, 1.12), _def, 1.0, 0.34)
	flight.add_child(stone)
	_stones.append(stone)
	var accent: Color = _def.accent if _def != null else EarthFx.DUST
	var main: Color = _def.main if _def != null else EarthFx.BAND
	for i: int in 3:
		var line: Node3D = EarthFx.speed_line(size * (5.6 - i * 1.3), size * 0.42, [accent, EarthFx.DUST, main][i])
		line.position = Vector3([-0.62, 0.12, 0.62][i] * size, [0.30, -0.5, 0.12][i] * size, size * 0.5)
		flight.add_child(line)
		_lines.append(line)


## Which strike of the string the thrower is on, as its body shows it.
func _string() -> int:
	var shot: Projectile = get_parent() as Projectile
	if shot == null:
		return 0
	var world: SimWorld = shot.get_parent() as SimWorld
	if world == null or shot.owner_slot < 0 or shot.owner_slot >= world.fighters.size():
		return 0
	return int(world.fighters[shot.owner_slot].get_meta(&"light_string", 0))


func _place(u: float) -> void:
	for i: int in _flights.size():
		_flights[i].position = offset(u, _sides[i])


func _process(_delta: float) -> void:
	var here: Vector3 = (get_parent() as Node3D).global_position if get_parent() is Node3D else global_position
	if _from == Vector3.INF:
		_from = here
	_place(Vector2(here.x - _from.x, here.z - _from.z).length() / _reach)
	var d: int = Stepped.drawing()
	for i: int in _stones.size():
		_stones[i].rotation = Vector3(d * 1.1 + i, d * 0.5, 0)
	for i: int in _lines.size():
		_lines[i].scale.z = 1.0 if (d + i) % 2 == 0 else 0.7
