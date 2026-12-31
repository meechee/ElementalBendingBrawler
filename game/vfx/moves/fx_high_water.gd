class_name FxHighWater
extends Node3D
## High Water: a swell drawn up out of the floor in front of the Tidewright
## until it stands three times their height, broad at the foot, narrow in the
## waist and hooked over at the top, where it tears into claws of foam. It
## stands a moment and then falls, opening out down the length and the width
## of the lane. One broad body carries it; the strokes that sweep up its back
## are what comes free as the claws. It is drawn from the move itself, so it is
## always exactly where the rules have it, and falls apart if that is broken.

const POINTS: int = 16
const TALL: float = 4.5
## Metres in front of the fighter it stands.
const AHEAD: float = 1.7
const COLLAPSE: float = 4.0
## Strokes thrown up all round where it leaves the floor, and points in each.
const SPRAY: int = 14
const THROWN: int = 12

## The strokes on the body. Where round it each lies, turns from the right; how
## far across the lane it falls, -1 to 1; how far along the body it lets go of
## it, and how long the claw is from there, metres.
const STROKES: Array[Vector4] = [
	Vector4(0.62, -0.10, 0.84, 1.15), Vector4(0.86, 0.55, 0.74, 1.05), Vector4(0.36, -0.58, 0.78, 1.10),
	Vector4(0.08, 0.98, 0.64, 0.85), Vector4(0.50, -0.98, 0.58, 0.80), Vector4(0.22, 0.26, 0.90, 0.95),
	Vector4(0.74, 0.80, 0.90, 0.80),
]
## Half as thick as the body is, from the floor to the tip.
const GIRTH: Array[float] = [1.42, 0.78, 0.54, 0.50, 0.60, 0.72, 0.62, 0.36, 0.04]

var fighter: Fighter
var move: MoveBehaviour
var _ropes: Array[MeshInstance3D] = []
var _spray: Array[MeshInstance3D] = []
var _collar: MeshInstance3D
var _whirl: MeshInstance3D
var _picture: float = -1.0
var _shown := Shown.new()
var _way := Vector3.FORWARD
var _length: float = 12.0
var _last: Dictionary = {}
var _over: int = -1


static func over(who: Fighter) -> FxHighWater:
	var out := FxHighWater.new()
	out.fighter = who
	out.move = who.current
	return out


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	for i: int in STROKES.size() + 1:
		var s: MeshInstance3D = WaterFx.body(11 + i * 9, 7.0 if i == 0 else 9.0)
		var paint: ShaderMaterial = s.material_override
		# White only as torn tips, never as rings of bubbles.
		paint.set_shader_parameter(&"curling", 0.0)
		paint.set_shader_parameter(&"dries", 0.0)
		paint.set_shader_parameter(&"sided", 0.46)
		paint.set_shader_parameter(&"wander", 0.18 if i == 0 else 0.14)
		if i == 0:
			paint.set_shader_parameter(&"lanes", 2.6)
		elif i % 2 == 0:
			# Laid on in a thinner wash, so that they show on the body.
			paint.set_shader_parameter(&"main_color", WaterFx.MAIN.lerp(WaterFx.LIGHT, 0.45))
		add_child(s)
		_ropes.append(s)
	for i: int in SPRAY:
		var d: MeshInstance3D = WaterFx.body(131 + i * 5, 3.0)
		d.mesh = _tongue(0.95 + 0.25 * sin(i * 3.3), 0.75 + 0.30 * sin(i * 1.7))
		WaterFx.fine(d)
		if i % 3 != 0:
			(d.material_override as ShaderMaterial).set_shader_parameter(&"main_color", WaterFx.LIGHT.lerp(WaterFx.FOAM, 0.55 if i % 3 == 1 else 0.0))
		add_child(d)
		_spray.append(d)
	# Broken foam on the floor, over the line where the two meet.
	var foam: Array[Dictionary] = []
	for i: int in 6:
		foam.append({"points": Paint.arc(1.55 + 0.10 * sin(i * 2.3), i * 61.0, 74.0 + 12.0 * sin(i * 1.7)), "width": 0.42 + 0.12 * sin(i * 3.1), "shape": Vector3(0.15, 1.0, 0.1)})
	_collar = Paint.node(Paint.many(foam), Paint.stroke([WaterFx.FOAM, Color.WHITE, WaterFx.LIGHT] as Array[Color], 13, {&"lie_flat": 1.0, &"ragged": 0.6, &"dry_from": 0.4}))
	add_child(_collar)
	var arcs: Array[Dictionary] = []
	for i: int in 7:
		arcs.append({"points": Paint.arc(0.9 + 0.24 * i, i * 137.0, 150.0 - i * 9.0), "width": 0.20 - 0.015 * i, "shape": Vector3(0.1, 1.0, 0.15)})
	_whirl = Paint.node(Paint.many(arcs), Paint.stroke(WaterFx.FILM, 9, {&"lie_flat": 1.0, &"ragged": 0.45, &"dry_from": 0.6}))
	add_child(_whirl)
	_draw()


func _process(_delta: float) -> void:
	if Stepped.picture() != _picture:
		_draw()


func _draw() -> void:
	_picture = Stepped.picture()
	var going: bool = is_instance_valid(fighter) and fighter.status == Fighter.Status.MOVE and fighter.current == move
	if _over < 0 and (not going or move.t > move.settles_at() - 8):
		_over = Stepped.tick()
	if _over >= 0:
		var age: float = Stepped.age(_over)
		if age >= COLLAPSE or age < 0.0:
			queue_free()
			return
		var gone: float = 0.12 + 0.88 * age / COLLAPSE
		(_collar.material_override as ShaderMaterial).set_shader_parameter(&"wear", gone if _whirl.visible else 1.0)
		for mi: MeshInstance3D in _spray:
			WaterFx.wear(mi, maxf(gone, 0.3) if _whirl.visible else 1.0)
		for mi: MeshInstance3D in _ropes:
			WaterFx.wear(mi, gone)
			mi.position = _way * 0.45 * age + Vector3(0, -0.07 * age * age, 0)
		(_whirl.material_override as ShaderMaterial).set_shader_parameter(&"wear", gone)
		return
	var t: float = _shown.at(move.t)
	var up: int = move.data.startup
	if t < up:
		_way = Vector3(fighter.facing.x, 0, fighter.facing.y)
		_stand(clampf((t - 6.0) / (up - 10), 0.0, 1.0), t)
		return
	var hangs: int = int(move.data.params["hangs"])
	var falls: float = float(move.data.params["falls"])
	_length = move.call(&"lane")
	_topple(clampf((t - up - hangs) / falls, 0.0, 1.0), t)


## Rising: `grown` 0 to 1.
func _stand(grown: float, t: float) -> void:
	var foot: Vector3 = MoveFx.seen_at(fighter) * Vector3(1, 0, 1) + _way * AHEAD
	_whirl.position = foot + Vector3(0, 0.04, 0)
	_whirl.rotation.y = -t * 0.16
	_whirl.scale = Vector3.ONE * lerpf(1.5, 0.95, grown)
	_collar.position = foot + Vector3(0, 0.05, 0)
	_collar.rotation.y = -t * 0.05
	_collar.scale = Vector3.ONE * lerpf(0.55, 1.0, grown)
	_collar.visible = grown > 0.02
	for mi: MeshInstance3D in _ropes + _spray:
		mi.visible = grown > 0.02
	if grown <= 0.02:
		return
	var high: float = TALL * (1.0 - pow(1.0 - grown, 1.8))
	var axis := PackedVector3Array()
	for i: int in POINTS:
		axis.append(_column_at(foot, 1.0 - float(i) / (POINTS - 1), high, t))
	_paint_on(axis, lerpf(0.55, 1.0, grown), 0.0, 0.0, t)
	_break_round(foot, lerpf(0.55, 1.0, grown), 0.0, t)


## The torn skirt round the foot: flat tongues of water side by side, each
## hooked over the way the water turns, that rise and sink in their own time.
## They are sheets, not hoses: a hose that points at the eye is a ringed dot.
## As the water leaves (`gone` 0 to 1) they run out over the floor and tear.
func _break_round(foot: Vector3, full: float, gone: float, t: float) -> void:
	(_collar.material_override as ShaderMaterial).set_shader_parameter(&"wear", gone)
	_collar.position = foot + Vector3(0, 0.05, 0)
	_collar.scale = Vector3.ONE * (full + 0.5 * gone)
	for d: int in SPRAY:
		var up: float = (0.95 + 0.30 * sin(d * 1.9) + 0.22 * sin(t * 0.19 + d * 2.4)) * full * (1.0 - 0.5 * gone)
		var out: float = full * (1.0 + 0.05 * sin(d * 2.7)) + 0.6 * gone
		_spray[d].position = foot
		_spray[d].rotation.y = TAU * (d + 0.35 * sin(d * 5.1)) / SPRAY + t * 0.03
		_spray[d].scale = Vector3(out, up, out)
		WaterFx.wear(_spray[d], pow(gone, 1.4))
		Bodies.keep_clear(_spray[d], fighter, 1.05, 0.34)


## One tongue of the skirt, `wide` metres at the floor and `tall`, bent round
## the foot and leaning out, its tip hooked over to one side.
static func _tongue(wide: float, tall: float) -> ArrayMesh:
	var rows: Array[PackedVector3Array] = []
	var foam := PackedFloat32Array()
	for i: int in THROWN:
		var u: float = 1.0 - float(i) / (THROWN - 1)
		var turn: float = u * u * 2.3
		var middle := Vector2(0.62 * (1.0 - cos(turn)) * tall, sin(minf(u * 2.0, PI * 0.5)) * tall - 0.30 * tall * maxf(u - 0.7, 0.0) / 0.3)
		var half: float = 0.5 * wide * (0.02 + 0.98 * pow(1.0 - u, 0.7))
		# Across it: level at the floor, and turned over with the tip.
		var level := Vector2(cos(turn * 0.8), -sin(turn * 0.8))
		var row := PackedVector3Array()
		for k: int in 7:
			var at: Vector2 = middle + level * half * (k / 3.0 - 1.0)
			var far: float = 1.50 + 0.10 * u + 0.28 * u * u
			row.append(Vector3(sin(at.x / far) * far, at.y - 0.04, cos(at.x / far) * far))
		rows.append(row)
		foam.append(0.0)
	return Bodies.sheet(rows, foam)


## Up from the floor leaning back, and over at the top: forwards, and to one
## side as well, so that the hook shows from behind too.
func _column_at(foot: Vector3, u: float, high: float, t: float) -> Vector3:
	var side: Vector3 = _way.cross(Vector3.UP)
	# The top third is the lip: most of the way round a circle.
	var round_it: float = maxf(u - 0.66, 0.0) / 0.34 * 4.0
	var lip: float = 0.27 * high
	var tall: float = high * 0.73 * sin(minf(u / 0.66, 1.0) * PI * 0.5) + lip * sin(minf(round_it, PI * 0.5)) \
		- lip * (1.0 - sin(maxf(round_it, PI * 0.5)))
	var over: float = lip * (1.0 - cos(round_it)) * lerpf(1.0, 0.8, maxf(u - 0.66, 0.0) / 0.34)
	var sway: float = sin(u * 3.0 - t * 0.10) * 0.12 * u
	return foot + Vector3(0, tall, 0) + side * (sway - 0.35 * sin(PI * minf(u / 0.66, 1.0)) + 0.72 * over) \
		+ _way * (-0.45 * sin(PI * minf(u / 0.66, 1.0)) + 0.70 * over)


## Falling: `gone` 0 to 1 along the lane.
func _topple(gone: float, t: float) -> void:
	_whirl.visible = false
	var foot: Vector3 = MoveFx.seen_at(fighter) * Vector3(1, 0, 1)
	var from: Vector3 = foot + _way * AHEAD
	var axis := PackedVector3Array()
	for i: int in POINTS:
		# The back of it leaves the floor and comes along.
		var u: float = 1.0 - float(i) / (POINTS - 1)
		axis.append(_column_at(from, u, TALL, t).lerp(_arch(foot, lerpf(0.62 * gone * gone, 1.0, u), gone), smoothstep(0.0, 0.45, gone)))
	var wide: float = float(move.data.params["width"]) * 0.5
	_paint_on(axis, 1.0, smoothstep(0.0, 0.75, gone), wide, t)
	_break_round(from, 1.0, clampf(gone * 2.2, 0.0, 1.0), t)


## Along the arch from the floor by the fighter (`u` 0) to its front.
func _arch(foot: Vector3, u: float, gone: float) -> Vector3:
	var near: Vector3 = foot + _way * lerpf(AHEAD, 1.3, gone) + Vector3(0, 0.10, 0)
	var tip: Vector3 = foot + _way * lerpf(AHEAD - 0.5, _length, gone) + Vector3(0, lerpf(TALL, 0.32, pow(gone, 1.7)), 0)
	var bend: Vector3 = foot + _way * lerpf(AHEAD, _length * 0.62, gone) + Vector3(0, lerpf(TALL * 0.55, 1.7, gone), 0)
	return near.lerp(bend, u).lerp(bend.lerp(tip, u), u)


## The body along `axis` (its front first), `full` of its girth, and the strokes
## on it; they lie side by side across `wide` metres either way as `fan` goes
## to 1.
func _paint_on(axis: PackedVector3Array, full: float, fan: float, wide: float, t: float) -> void:
	var side: Vector3 = _way.cross(Vector3.UP)
	var girth := PackedFloat32Array()
	for i: int in POINTS:
		var u: float = 1.0 - float(i) / (POINTS - 1)
		girth.append(Stepped.along(GIRTH, u * (GIRTH.size() - 1)) * full * (1.0 + 0.07 * sin(u * 9.0 - t * 0.20)) * lerpf(1.0, 1.15, fan) * _drawn_out(u, fan))
	var flat: float = lerpf(1.0, 0.50, fan)
	Bodies.along(_ropes[0], axis, girth, WaterFx.tip_foam(POINTS, 0.1, 0.0), flat, side.lerp(Vector3.UP, fan).normalized())
	for s: int in STROKES.size():
		var at: Vector4 = STROKES[s]
		var line := PackedVector3Array()
		var radii := PackedFloat32Array()
		# Where it comes free of the body, and which way it goes from there.
		var free: float = lerpf(at.z, 0.90, fan)
		var root: Vector3 = _on_body(axis, girth, free, at, fan, wide, t)
		var before: Vector3 = _on_body(axis, girth, free - 0.08, at, fan, wide, t)
		var way: Vector3 = (root - before).normalized()
		var out: Vector3 = (root - _along(axis, free)).normalized().lerp(_way, 0.5).normalized()
		var long: float = at.w * full * (1.0 + 0.12 * sin(t * 0.16 + s * 1.9))
		for i: int in POINTS:
			var k: float = float(i) / (POINTS - 1)
			# The first two fifths of it are the claw, tip first.
			if k < 0.4:
				var c: float = 1.0 - k / 0.4
				var turn: float = c * c * 2.7
				line.append(root + (way * sin(turn) / 1.7 + out * c * 0.45 * (1.0 - fan) - Vector3.UP * (1.0 - cos(turn)) / 2.7 * 1.2) * long + way * long * 0.5 * c * (1.0 - c))
			else:
				line.append(_on_body(axis, girth, lerpf(free, 0.02, (k - 0.4) / 0.6), at, fan, wide, t))
			line[i].y = maxf(line[i].y, 0.08)
			radii.append((1.0 if k < 0.4 else _drawn_out(1.0 - (k - 0.4) / 0.6, fan)) * (0.02 + 0.98 * pow(sin(PI * pow(k, 0.85)), 1.3)) * (0.40 + 0.05 * (s % 3)) * full * lerpf(1.0, 1.15, fan))
		Bodies.along(_ropes[s + 1], line, radii, WaterFx.tip_foam(POINTS, 0.1, 0.0), lerpf(1.0, 0.6, fan), side.lerp(Vector3.UP, fan).normalized())
	for mi: MeshInstance3D in _ropes:
		(mi.material_override as ShaderMaterial).set_shader_parameter(&"dries", 0.62 * fan)
		Bodies.keep_clear(mi, fighter, 1.05, 0.34)


## Once it leaves the floor its foot is drawn out to a point behind it.
func _drawn_out(u: float, fan: float) -> float:
	return lerpf(1.0, 0.04 + 0.96 * smoothstep(0.0, 0.62, u), smoothstep(0.05, 0.6, fan))


func _along(axis: PackedVector3Array, u: float) -> Vector3:
	var at: float = clampf(1.0 - u, 0.0, 1.0) * (POINTS - 1)
	return axis[int(at)].lerp(axis[mini(int(at) + 1, POINTS - 1)], at - floorf(at))


## A spot `u` of the way up the body and half sunk in it, a little further
## round the higher it is; or in its own strip of the lane once it falls.
func _on_body(axis: PackedVector3Array, girth: PackedFloat32Array, u: float, at: Vector4, fan: float, wide: float, t: float) -> Vector3:
	var side: Vector3 = _way.cross(Vector3.UP)
	var middle: Vector3 = _along(axis, u)
	var run: Vector3 = (_along(axis, u + 0.06) - _along(axis, u - 0.06)).normalized()
	var over: Vector3 = side.cross(run).normalized()
	var a: float = (at.x + 0.22 * u) * TAU
	var k: float = clampf(1.0 - u, 0.0, 1.0) * (POINTS - 1)
	var thick: float = lerpf(girth[int(k)], girth[mini(int(k) + 1, POINTS - 1)], k - floorf(k))
	var on: Vector3 = middle + (run.cross(over).normalized() * cos(a) + over * sin(a)) * thick * 0.80
	if fan <= 0.0:
		return on
	var low: Vector3 = _along(axis, u - 0.10 * absf(at.y))
	low.y *= 1.0 - 0.28 * absf(at.y)
	return on.lerp(low + side * (at.y * wide * lerpf(0.35, 1.0, sqrt(maxf(u, 0.0))) + sin(u * 6.0 - t * 0.30 + at.x * 9.0) * 0.16) + Vector3.UP * thick * 0.35, fan)
