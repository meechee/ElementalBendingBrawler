extends Node3D
## Mason's Three: a fist-sized cobble sent off the heel of the hand. It
## tumbles on the drawing clock and drags three straight grit lines. Each
## line is two crossed blades, so it shows from the side and from above.

var _body: Node3D
var _lines: Array[Node3D] = []


func setup(def: ElementDef, data: MoveData) -> void:
	var size: float = data.radius * 1.35
	var seed_value: int = randi()
	_body = EarthFx.stone(size, seed_value, Vector3(1, 0.82, 1.12), def, 1.0, 0.34)
	add_child(_body)
	var accent: Color = def.accent if def != null else EarthFx.DUST
	for i: int in 3:
		var line: Node3D = EarthFx.speed_line(size * (3.6 - i * 0.7), size * 0.3, Color(accent if i != 1 else EarthFx.DUST, 0.9))
		line.position = Vector3([-0.62, 0.12, 0.62][i] * size, [0.28, -0.5, 0.1][i] * size, size * 0.5)
		add_child(line)
		_lines.append(line)


func _process(_delta: float) -> void:
	var d: int = Stepped.drawing()
	_body.rotation = Vector3(d * 1.1, d * 0.5, 0)
	for i: int in _lines.size():
		_lines[i].scale.z = 1.0 if (d + i) % 2 == 0 else 0.7
