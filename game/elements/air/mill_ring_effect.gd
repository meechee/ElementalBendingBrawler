extends SwingEffect
## Mill Turn: a flat ring of wind let out by one whole turn of the body. It
## is broken by four gaps, opens to the reach of the blow and goes on round
## a quarter of a circle as it thins; a smaller one turns above it, and dust
## goes out along the floor under both.

const ARCS: int = 4
const OUT: Array[float] = [0.42, 0.82, 1.0, 1.06, 1.09]
const WEAR: Array[float] = [0.0, 0.0, 0.18, 0.46, 0.78, 1.0]
## How far round each piece runs, of the 90 degrees it has.
const SWEEP: float = 68.0
const POINTS: int = 14

var _ring: Array[MeshInstance3D] = []
var _upper: Array[MeshInstance3D] = []
var _sweeps: MeshInstance3D


func _build() -> void:
	drawings = 5
	for i: int in ARCS:
		var low: MeshInstance3D = WindFx.body(i * 9 + 1, 16.0, 0.45)
		add_child(low)
		_ring.append(low)
		var high: MeshInstance3D = WindFx.body(i * 9 + 5, 16.0, 0.40)
		add_child(high)
		_upper.append(high)
	var lines: Array[Dictionary] = []
	for i: int in 7:
		lines.append({"points": Paint.arc(0.62 + 0.05 * (i % 3), i * 51.0, 40.0, 8, 0.0, 0.22), "width": 0.10, "shape": Vector3(0.1, 1.0, 0.1)})
	_sweeps = Paint.node(Paint.many(lines), Paint.stroke(EarthFx.DUST_TONES, 3, {&"lie_flat": 1.0, &"ragged": 0.6, &"dry_from": 0.4}))
	_sweeps.position.y = 0.04
	add_child(_sweeps)


func _show(age: float) -> void:
	var out: float = Stepped.along(OUT, age)
	var worn: float = Stepped.along(WEAR, age)
	var round_: float = -30.0 * age
	for i: int in ARCS:
		var from: float = i * 90.0 + round_
		# Each piece climbs a little along its length, like the vanes of a mill.
		Bodies.along(_ring[i], WindFx.arc(data.reach * out, from, SWEEP, 0.95, 0.22, -0.18 * out), WindFx.taper(POINTS, 0.78 * out, 0.4),
			WindFx.thinning(POINTS, 0.5, 0.6))
		WindFx.wear(_ring[i], worn)
		Bodies.along(_upper[i], WindFx.arc(data.reach * out * 0.66, from + 40.0 - round_ * 0.6, SWEEP * 0.8, 1.35, 0.18, -0.1), WindFx.taper(POINTS, 0.40, 0.4),
			WindFx.thinning(POINTS, 0.4, 0.7))
		WindFx.wear(_upper[i], worn + 0.12)
		for band: MeshInstance3D in [_ring[i], _upper[i]]:
			Bodies.keep_clear(band, fighter, 2.0, 0.36)
	_sweeps.scale = Vector3(data.reach * out, 1.0, data.reach * out)
	_sweeps.rotation.y = deg_to_rad(12.0 * age)
	(_sweeps.material_override as ShaderMaterial).set_shader_parameter(&"wear", 0.1 + 0.9 * age / drawings)
