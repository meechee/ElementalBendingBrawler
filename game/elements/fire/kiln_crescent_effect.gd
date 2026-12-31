extends SwingEffect
## Kiln Door: the heel throws a door of flame open in front of the fighter.
## A band sweeps round after the foot, hangs there burning for as long as it
## hurts to walk into, yellow along the inside, with tongues that lean on the
## way it was thrown and climb.

const POINTS: int = 24
const TONGUES: int = 11
## How much of the band there is, by drawing.
const OPEN: Array[float] = [0.55, 1.0]
const WEAR: Array[float] = [0.0, 0.0, 0.08, 0.30, 0.66, 0.95]
const HIGH: float = 1.0

var _band: MeshInstance3D
var _inner: MeshInstance3D
var _tongues: Array[MeshInstance3D] = []
var _scorch: MeshInstance3D
var _halo: MeshInstance3D
var _far: float = 2.6
## Which way the heel comes round: 1 from the right to the left.
var _side: float = 1.0


func _build() -> void:
	drawings = 5
	_far = data.reach - 0.35
	_band = FireFx.body(5, 13.0, 0.22, 0.9)
	add_child(_band)
	_inner = FireFx.body(9, 16.0, 0.22, 1.1)
	add_child(_inner)
	for i: int in TONGUES:
		var t: MeshInstance3D = FireFx.body(20 + i, 9.0, 0.8, 1.1)
		add_child(t)
		_tongues.append(t)
	_scorch = Paint.node(Paint.once("kiln scorch %.2f %.0f" % [_far, data.arc_degrees], func() -> Array[Dictionary]: return [
		{"points": Paint.arc(_far, data.arc_degrees * 0.5, -data.arc_degrees), "width": 0.55, "shape": Vector3(0.2, 1.0, 0.1)},
		{"points": Paint.arc(_far * 0.84, data.arc_degrees * 0.38, -data.arc_degrees * 0.7), "width": 0.22, "shape": Vector3(0.1, 1.0, 0.1)},
	]), Paint.stroke(FireFx.SCORCH, 4, {&"lie_flat": 1.0, &"ragged": 0.6, &"dry_from": 0.4}))
	_scorch.position.y = 0.035
	add_child(_scorch)
	_halo = FireFx.halo(6.0, 0.30)
	_halo.position = Vector3(0, HIGH, -_far * 0.8)
	add_child(_halo)


func _show(age: float) -> void:
	var open: float = Stepped.along(OPEN, age)
	var worn: float = Stepped.along(WEAR, age)
	var half: float = deg_to_rad(data.arc_degrees) * 0.5
	var head: float = lerpf(-half, half, open)
	var line := PackedVector3Array()
	var within := PackedVector3Array()
	for i: int in POINTS:
		var a: float = lerpf(head, -half, float(i) / (POINTS - 1))
		var high: float = _height(a / half, age)
		line.append(_at(a, _far, high))
		within.append(_at(a, _far - 0.26, high - 0.05))
	var radii := PackedFloat32Array()
	for i: int in POINTS:
		var u: float = float(i) / (POINTS - 1)
		# Broad in the middle, a point at either end.
		radii.append(0.42 * minf(1.0, minf(pow(u * 5.0, 0.8), pow((1.0 - u) * 2.2, 0.8))) * (0.88 + 0.12 * sin(i * 1.9 + age * 2.0)) + 0.004)
	Bodies.along(_band, line, radii, FireFx.heat(POINTS, 0.35), 0.62, Vector3.UP)
	FireFx.wear(_band, worn)
	for i: int in POINTS:
		radii[i] *= 0.48
	var hot := PackedFloat32Array()
	hot.resize(POINTS)
	hot.fill(1.6)
	Bodies.along(_inner, within, radii, hot, 0.8, Vector3.UP)
	FireFx.wear(_inner, worn * 1.25)
	for i: int in TONGUES:
		var u: float = (i + 0.7) / (TONGUES + 0.4)
		var a: float = lerpf(-half, half, u)
		_tongues[i].visible = a < head + 0.05
		if not _tongues[i].visible:
			continue
		var beat: float = sin(age * 2.4 + i * 2.1)
		var root: Vector3 = _at(a, _far - 0.05, _height(a / half, age) - 0.1)
		# On round the way it came, out, and up.
		var tip: Vector3 = _at(a + 0.42 + 0.06 * beat, _far + 0.38 + 0.12 * (i % 2), _height(a / half, age) + 0.62 + 0.26 * beat + 0.12 * age)
		FireFx.throw(_tongues[i], root, tip, 0.62, 0.12, Vector3.ZERO, 0.5, 0.8, 0.5)
		FireFx.wear(_tongues[i], worn + 0.04 * (i % 3))
	(_scorch.material_override as ShaderMaterial).set_shader_parameter(&"wear", clampf((age - 2.0) / 3.0, 0.0, 1.0) * 0.8)
	(_halo.material_override as ShaderMaterial).set_shader_parameter(&"strength", 0.30 * (1.0 - age / 5.0))


## The heel drops as it comes round.
func _height(across: float, age: float) -> float:
	return HIGH + 0.10 - 0.22 * across * _side + 0.05 * age


func _at(a: float, far: float, high: float) -> Vector3:
	return Vector3(-sin(a) * _side * far, high, -cos(a) * far)
