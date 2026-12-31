extends Node3D
## Spark Volley: a dart of flame. A hard yellow point, a body no longer than
## a forearm, and a metre of tail that frays out behind.

const POINTS: int = 10

var _body: MeshInstance3D
var _tail: MeshInstance3D
var _born: int = 0
var _picture: float = -1.0


func setup(_def: ElementDef, data: MoveData) -> void:
	var thick: float = data.radius * 2.0
	_tail = FireFx.body(3, 8.0, 0.75, 1.8)
	add_child(_tail)
	_body = FireFx.body(5, 5.0, 0.0, 1.5)
	(_body.material_override as ShaderMaterial).set_shader_parameter(&"swell", 0.2)
	add_child(_body)
	add_child(FireFx.halo(1.5, 0.45))
	var line := PackedVector3Array()
	for i: int in POINTS:
		line.append(Vector3(0, 0, -0.28 + 0.62 * i / (POINTS - 1)))
	var hot := PackedFloat32Array()
	hot.resize(POINTS)
	hot.fill(1.4)
	Bodies.along(_body, line, FireFx.tongue(POINTS, thick * 0.62, 0.38, 0.12), hot)


func _ready() -> void:
	_born = Stepped.tick()
	_draw()


func _process(_delta: float) -> void:
	if Stepped.picture() != _picture:
		_draw()


func _draw() -> void:
	_picture = Stepped.picture()
	# The tail pays out behind it: there is none yet in the hand.
	var long: float = 1.15 * clampf(0.25 + Stepped.age(_born) * 0.8, 0.0, 1.0)
	var line := PackedVector3Array()
	var radii := PackedFloat32Array()
	for i: int in POINTS:
		# The frayed end first.
		var u: float = 1.0 - float(i) / (POINTS - 1)
		line.append(Vector3(sin(u * 5.0 - _picture * 1.7) * 0.07 * u, cos(u * 4.0 - _picture * 1.3) * 0.06 * u + 0.05 * u, -0.18 + long * u))
		radii.append(0.17 * minf(1.0, 0.4 + u * 4.0) * pow(1.0 - u, 0.6) + 0.004)
	Bodies.along(_tail, line, radii, FireFx.heat(POINTS, 1.0))
