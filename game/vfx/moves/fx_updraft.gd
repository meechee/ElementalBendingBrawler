class_name FxUpdraft
extends DrawnFx
## Updraft: a ring of dust pushed out where they stood, and three open turns
## of wind that wind up from the floor after them.

const TURNS: int = 4
const POINTS: int = 18
## Where the head and the tail of each turn have got to, by drawing, as
## shares of the whole height.
const HEAD: Array[float] = [0.25, 0.66, 0.92, 1.06, 1.12, 1.16, 1.18]
const TAIL: Array[float] = [0.0, 0.04, 0.16, 0.34, 0.52, 0.68, 0.82]

var height: float = 3.4
var seed_value: int = 0
var _winds: Array[MeshInstance3D] = []


static func make(high: float, any_seed: int) -> FxUpdraft:
	var u := FxUpdraft.new()
	u.height = high
	u.seed_value = any_seed
	return u


func _build() -> void:
	drawings = HEAD.size()
	for i: int in TURNS:
		var mi: MeshInstance3D = WindFx.body(seed_value + i * 5, 12.0, 0.18, 3.0)
		add_child(mi)
		_winds.append(mi)


func _draw_age(age: float) -> void:
	var head: float = Stepped.along(HEAD, age)
	var tail: float = Stepped.along(TAIL, age)
	for i: int in TURNS:
		var points := PackedVector3Array()
		for k: int in POINTS:
			var u: float = lerpf(head, tail, float(k) / (POINTS - 1))
			var a: float = TAU * i / TURNS + u * (3.6 + 1.6 * rnd(seed_value, i + 5)) + age * 0.25
			var wide: float = lerpf(1.0, 0.55, clampf(u, 0.0, 1.0)) * (0.85 + 0.3 * rnd(seed_value, i)) + 0.05 * age
			points.append(Vector3(sin(a) * wide, 0.08 + u * height * 0.92, -cos(a) * wide))
		Bodies.along(_winds[i], points, WindFx.taper(POINTS, 0.10 + 0.10 * rnd(seed_value, i + 9), 0.3), WindFx.thinning(POINTS, 0.4, 0.7), 0.6, Vector3.UP)
		WindFx.wear(_winds[i], age / drawings * 0.7)
