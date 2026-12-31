class_name FxSplash
extends DrawnFx
## Water breaking on something: ribbons of it thrown up and out that curl
## over and fall back, the drops that got away, and rings that spread on the
## floor. `way` leans it.

const LASTS: int = 7
## Drawings a second, as time goes for the water in the air.
const STEP: float = 3.0 * Sim.DT
const POINTS: int = 7
const DROPS: int = 3
## A foot in a puddle: less than this and only a few ribbons go up.
const SMALL: float = 0.3
const FALLS: float = 11.0
## How far behind its head a ribbon ends, seconds.
const TAIL: float = 0.27

var size: float = 1.0
var seed_value: int = 0
var way := Vector3.UP
## On the floor it spreads in rings; in the air there is only what is thrown.
var on_floor: bool = true
var _arms: Array[MeshInstance3D] = []
var _throws: Array[Vector3] = []
var _thick: Array[float] = []
var _rings: MeshInstance3D


static func make(big: float, seed_number: int, towards: Vector3 = Vector3.UP, floor_too: bool = true) -> FxSplash:
	var s := FxSplash.new()
	s.size = big
	s.seed_value = seed_number
	s.way = towards.normalized()
	s.on_floor = floor_too
	return s


func _build() -> void:
	drawings = LASTS
	var lean: Vector3 = Vector3(way.x, 0.0, way.z)
	# Off a body there is less of it, and further apart, to see them through.
	var many: int = 5 if on_floor else 4
	if size < SMALL:
		many = 3
	var share: float = 1.0 if on_floor else 0.62
	var fast: float = 1.0 if on_floor else 1.6
	for i: int in many + DROPS:
		var drop: bool = i >= many
		var a: float = TAU * (float(i) / many + 0.35 * rnd(seed_value, i))
		var out: float = lerpf(1.1, 2.3, rnd(seed_value, i + 20)) * (1.35 if drop else 1.0) * fast
		var up: float = lerpf(2.0, 3.6, rnd(seed_value, i + 40)) * (1.15 if drop else 1.0)
		var throw: Vector3 = Vector3(cos(a) * out, up, sin(a) * out) + lean * 2.4
		_throws.append(throw)
		_thick.append(0.075 if drop else lerpf(0.17, 0.30, rnd(seed_value, i + 60)) * share)
		var mi: MeshInstance3D = WaterFx.body(seed_value + i * 5, 3.0)
		WaterFx.fine(mi)
		add_child(mi)
		_arms.append(mi)
	if not on_floor:
		return
	_rings = Paint.node(rings(seed_value), Paint.stroke(WaterFx.FILM, seed_value + 2, {&"lie_flat": 1.0, &"ragged": 0.4, &"dry_from": 0.5}))
	_rings.position.y = 0.03
	add_child(_rings)


## The rings it leaves on the floor.
static func rings(any_seed: int) -> ArrayMesh:
	var v: int = posmod(any_seed, Paint.VARIANTS)
	return Paint.once("splash rings %d" % v, func() -> Array[Dictionary]: return [
		{"points": Paint.arc(0.62, 360.0 * rnd(v, 1), 250.0), "width": 0.11, "shape": Vector3(0.1, 1.0, 0.2)},
		{"points": Paint.arc(0.95, 360.0 * rnd(v, 2), 190.0), "width": 0.09, "shape": Vector3(0.1, 1.0, 0.2)},
		{"points": Paint.arc(1.25, 360.0 * rnd(v, 3), 140.0), "width": 0.07, "shape": Vector3(0.1, 1.0, 0.2)},
	])


func _draw_age(age: float) -> void:
	# It has already burst open on its first drawing.
	var now: float = (age + 2.6) * STEP
	var many: int = _arms.size() - DROPS
	for i: int in _arms.size():
		var drop: bool = i >= many
		var points := PackedVector3Array()
		var radii := PackedFloat32Array()
		var foam := PackedFloat32Array()
		var tail: float = TAIL * (0.35 if drop else 1.0)
		for k: int in POINTS:
			var u: float = float(k) / (POINTS - 1)
			var t: float = maxf(now - tail * u, 0.0)
			# It curls as it goes, a little to one side.
			var at: Vector3 = _throws[i].rotated(Vector3.UP, 0.9 * t * (1.0 if i % 2 == 0 else -1.0)) * t
			at.y -= 0.5 * FALLS * t * t
			points.append(at * size)
			# Pointed at the head, full a third of the way back, then drawn out.
			var full: float = smoothstep(-0.10, 0.30, u) * (1.0 - 0.92 * smoothstep(0.30, 1.0, u))
			# No thicker than it is long yet, or it starts as a ball.
			radii.append(_thick[i] * size * full * lerpf(1.0, 0.6, age / LASTS) * clampf(now / TAIL, 0.3, 1.0))
			# Blue as it breaks, white once it is in the air.
			foam.append((0.9 if drop else 0.62) * clampf(age * 0.5, 0.0, 1.0) * (1.0 - smoothstep(0.06, 0.24, u)))
		Bodies.along(_arms[i], points, radii, foam)
		WaterFx.thin(_arms[i], Stepped.along([0.0, 0.0, 0.0, 0.12, 0.35, 0.62, 0.90], age))
	if _rings != null:
		_rings.scale = Vector3.ONE * size * lerpf(0.5, 1.25, clampf(age / 4.0, 0.0, 1.0))
		(_rings.material_override as ShaderMaterial).set_shader_parameter(&"wear", clampf(age / LASTS, 0.0, 1.0))
