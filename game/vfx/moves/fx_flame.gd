class_name FxFlame
extends DrawnFx
## Tongues of flame thrown out from a point: a flash off a fist, a jet from
## a heel, the six points of a dart going off, what comes off a blow. Each
## runs out, lets go and is eaten away.

const OUT: Array[float] = [0.65, 1.0, 1.12, 1.2]
const LET_GO: Array[float] = [0.0, 0.08, 0.40, 0.70]
const WEAR: Array[float] = [0.0, 0.12, 0.52, 0.92]

var ways := PackedVector3Array()
var thick: float = 0.3
var rise: float = 0.15
var seed_value: int = 0
## Follow this until it is let go, or stay where it was put.
var bone: StringName = &""
var rig: FighterRig
var _bodies: Array[MeshInstance3D] = []
var _halo: MeshInstance3D


## One tongue each along `towards`, whose lengths are how far they go.
static func make(towards: PackedVector3Array, how_thick: float, seed_number: int, climbs: float = 0.15) -> FxFlame:
	var f := FxFlame.new()
	f.ways = towards
	f.thick = how_thick
	f.seed_value = seed_number
	f.rise = climbs
	return f


## `count` tongues round `way`, within `open` degrees of it, `long` metres.
static func burst(way: Vector3, count: int, long: float, open: float, seed_number: int) -> FxFlame:
	var axis: Vector3 = way.normalized()
	var u: Vector3 = axis.cross(Vector3.UP if absf(axis.y) < 0.9 else Vector3.RIGHT).normalized()
	var v: Vector3 = u.cross(axis)
	var out := PackedVector3Array()
	for i: int in count:
		var turn: float = TAU * (i + 0.5 * rnd(seed_number, i)) / count
		var off: float = deg_to_rad(open) * (0.7 + 0.3 * rnd(seed_number, i + 20))
		out.append((axis * cos(off) + (u * cos(turn) + v * sin(turn)) * sin(off)) * long * (0.75 + 0.35 * rnd(seed_number, i + 40)))
	return make(out, long * 0.34, seed_number, long * 0.12)


func _build() -> void:
	drawings = 4
	var longest: float = 0.0
	for i: int in ways.size():
		longest = maxf(longest, ways[i].length())
		var b: MeshInstance3D = FireFx.body(seed_value + i * 5, 10.0, 0.6, clampf(1.2 / maxf(ways[i].length(), 0.3), 0.8, 2.2))
		add_child(b)
		_bodies.append(b)
	_halo = FireFx.halo(longest * 1.5, 0.40)
	add_child(_halo)


func _draw_age(age: float) -> void:
	if rig != null and is_instance_valid(rig) and age <= 1.0:
		position = rig.point(bone)
	for i: int in _bodies.size():
		var way: Vector3 = ways[i]
		FireFx.throw(_bodies[i], way * Stepped.along(LET_GO, age), way * Stepped.along(OUT, age), thick, rise * (0.4 + age))
		FireFx.wear(_bodies[i], Stepped.along(WEAR, age) + 0.05 * (i % 2))
	(_halo.material_override as ShaderMaterial).set_shader_parameter(&"strength", 0.40 * clampf(1.0 - age / 2.5, 0.0, 1.0))
