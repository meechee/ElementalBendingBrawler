class_name FxFlecks
extends DrawnFx
## What breaks off a flame: small hooked scraps of it and thin bright sparks
## that fly on the way it was thrown, climb, and burn out.

const POINTS: int = 5
const LASTS: int = 8
const STEP: float = 3.0 * Sim.DT

var way := Vector3.FORWARD
var count: int = 7
var size: float = 1.0
var seed_value: int = 0
## Metres a second they leave at.
var speed: float = 5.0
## How far off `way` they may go, in degrees.
var open: float = 38.0
var _bits: Array[MeshInstance3D] = []
var _throws := PackedVector3Array()


static func make(towards: Vector3, how_many: int, big: float, seed_number: int, fast: float = 5.0, spread: float = 38.0) -> FxFlecks:
	var f := FxFlecks.new()
	f.way = towards.normalized()
	f.count = how_many
	f.size = big
	f.seed_value = seed_number
	f.speed = fast
	f.open = spread
	return f


func _build() -> void:
	drawings = LASTS
	var side: Vector3 = way.cross(Vector3.UP if absf(way.y) < 0.9 else Vector3.RIGHT).normalized()
	var over: Vector3 = side.cross(way)
	for i: int in count:
		var turn: float = TAU * (i + 0.6 * rnd(seed_value, i)) / count
		var off: float = deg_to_rad(open) * lerpf(0.25, 1.0, rnd(seed_value, i + 20))
		_throws.append((way * cos(off) + (side * cos(turn) + over * sin(turn)) * sin(off)) * speed * lerpf(0.55, 1.15, rnd(seed_value, i + 40)))
		var bit: MeshInstance3D = FireFx.body(seed_value + i * 3, 3.0, 0.3, 4.0)
		(bit.material_override as ShaderMaterial).set_shader_parameter(&"swell", 0.12)
		add_child(bit)
		_bits.append(bit)


func _draw_age(age: float) -> void:
	for i: int in _bits.size():
		# Every third one is a spark: long, thin and quick.
		var spark: bool = i % 4 == 3
		var long: float = 0.022 if spark else 0.018
		var points := PackedVector3Array()
		for k: int in POINTS:
			points.append(_at(i, maxf((age + 1.0) * STEP - long * k, 0.0)))
		if points[0].distance_to(points[POINTS - 1]) < 0.02:
			_bits[i].visible = false
			continue
		var thick: float = (0.045 if spark else lerpf(0.12, 0.24, rnd(seed_value, i + 60))) * size
		var hot := PackedFloat32Array()
		hot.resize(POINTS)
		hot.fill(1.2 if spark else 0.25)
		Bodies.along(_bits[i], points, FireFx.tongue(POINTS, thick, 0.62, 0.15), hot, 0.7)
		FireFx.thin(_bits[i], Stepped.along([0.0, 0.0, 0.08, 0.20, 0.36, 0.55, 0.76, 0.94], age))


## It slows in the air, and climbs the way hot things do.
func _at(i: int, t: float) -> Vector3:
	var sway: float = sin(t * 13.0 + i * 2.1) * 0.09 * minf(t * 6.0, 1.0)
	return (_throws[i] * (t - 0.9 * t * t) + Vector3(sway, 2.6 * t * t + 0.35 * t, sway * 0.6)) * size
