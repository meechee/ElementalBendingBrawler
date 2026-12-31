class_name FxFlame
extends DrawnFx
## A flash of flame thrown out from a point: off a fist, off a blow, the six
## points of a dart going off. Each way it goes is a heart and two or three
## licks that leave a moment later and get less far.

var ways := PackedVector3Array()
var thick: float = 0.3
var rise: float = 0.15
var seed_value: int = 0
## Start at this point of a body, or where it was put.
var bone: StringName = &""
var rig: FighterRig
var _fire: FlameField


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
	drawings = 8
	_fire = FlameField.new()
	add_child(_fire)
	var from: Vector3 = rig.point(bone) if rig != null and is_instance_valid(rig) and bone != &"" else global_position
	const AIR: float = 10.0
	for i: int in ways.size():
		var way: Vector3 = ways[i]
		for k: int in 3:
			var n: int = seed_value + i * 5 + k * 31
			var far: float = [1.0, 0.72, 0.5][k]
			var off := Vector3(rnd(n, 1) - 0.5, rnd(n, 2) - 0.4, rnd(n, 3) - 0.5) * way.length() * 0.30 * k
			_fire.lick(from + way * 0.1, (way * far + off) * AIR, thick * [1.0, 0.75, 0.6][k], lerpf(0.22, 0.40, rnd(n, 4)), [1.1, 0.8, 0.6][k], 1.1, AIR, 3.0 + rise * 14.0,
				0.018 * k)
	FireFx.sparks(_fire, from, ways[0] * 5.0, mini(ways.size() * 2, 8), seed_value)


func _draw_age(_age: float) -> void:
	pass
