extends Node3D
## Stomp and Send's rock: a banded boulder that pops out of the floor to
## chest height, sits as cover, and flies with speed lines when it is sent.
## The same script draws both the standing rock and the thrown one.

var _born: int = -1
var _rising: bool = false
var _body: Node3D
var _lines: Node3D
var _chips: Node3D
var _element: ElementDef
var _radius: float = 0.6
var _seed: int = 0


func setup(def: ElementDef, data: MoveData) -> void:
	_element = def
	_radius = data.radius * 1.15
	_seed = randi()
	_body = EarthFx.stone(_radius, _seed, Vector3(1, 1.1, 1), def, 1.0, 0.3)
	add_child(_body)
	# Speed lines trail a thrown rock. Hidden while it stands.
	_lines = Node3D.new()
	add_child(_lines)
	var accent: Color = def.accent if def != null else EarthFx.DUST
	for i: int in 5:
		var a: float = TAU * i / 5.0 + 0.4
		var line: Node3D = EarthFx.speed_line(_radius * (3.2 + 1.6 * DrawnFx.rnd(_seed, i)), _radius * 0.2,
			Color(accent if i % 2 == 0 else EarthFx.DUST, 0.9))
		line.position = Vector3(cos(a) * _radius * 0.8, sin(a) * _radius * 0.8, _radius * 0.3)
		_lines.add_child(line)


## Play the pop-up: three drawings from under the floor to standing.
func rise() -> void:
	_rising = true
	_born = Stepped.drawing()
	_lines.visible = false
	_chips = EarthFx.chips(6, _radius * 1.15, 0.08, _seed, _element)
	add_child(_chips)
	_step(0)


func _process(_delta: float) -> void:
	var d: int = Stepped.drawing()
	if _rising:
		_step(d - _born)
	elif _born < 0:
		# Thrown: tumble on the drawing clock, lines flickering between two lengths.
		_body.rotation = Vector3(d * 0.9, d * 0.37, 0)
		for i: int in _lines.get_child_count():
			(_lines.get_child(i) as Node3D).scale.z = 1.0 if (d + i) % 2 == 0 else 0.68


func _step(age: int) -> void:
	var rest: float = _radius * 1.02
	_body.position.y = [-0.5, rest + 0.34, rest - 0.05, rest][clampi(age, 0, 3)]
	_body.rotation.z = [0.3, -0.1, 0.04, 0.0][clampi(age, 0, 3)]
	if _chips != null:
		# Chips jump with the rock and land a drawing later.
		_chips.position.y = [0.0, 0.22, 0.05, 0.0][clampi(age, 0, 3)]
		_chips.scale = Vector3.ONE * [0.6, 1.15, 1.0, 1.0][clampi(age, 0, 3)]
	if age >= 3:
		_rising = false
