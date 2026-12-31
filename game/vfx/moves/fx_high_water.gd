class_name FxHighWater
extends Node3D
## High Water: a braid of five ropes of water drawn up out of the floor in
## front of the Tidewright while they circle, that stands a moment and then
## topples, coming apart into five long tongues that crash down the length
## and the width of the lane. It is drawn from the move itself, so it is always
## exactly where the rules have it, and it falls apart if the move is broken.

const POINTS: int = 16
const TALL: float = 5.0
## Metres in front of the fighter it stands.
const AHEAD: float = 1.7
const COLLAPSE: float = 4.0

var fighter: Fighter
var move: MoveBehaviour
var _ropes: Array[MeshInstance3D] = []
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
	for i: int in 5:
		var s: MeshInstance3D = WaterFx.body(11 + i * 9, 7.0 if i == 0 else 9.0)
		add_child(s)
		_ropes.append(s)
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
	for mi: MeshInstance3D in _ropes:
		mi.visible = grown > 0.02
	if grown <= 0.02:
		return
	var high: float = TALL * (1.0 - pow(1.0 - grown, 1.8))
	var axis := PackedVector3Array()
	for i: int in POINTS:
		axis.append(_column_at(foot, 1.0 - float(i) / (POINTS - 1), high, t))
	_braid(axis, lerpf(1.35, 1.0, grown), 0.0, 0.0, t)


func _column_at(foot: Vector3, u: float, high: float, t: float) -> Vector3:
	var side: Vector3 = _way.cross(Vector3.UP)
	var sway: float = sin(u * 3.6 - t * 0.13) * 0.26 * u
	return foot + Vector3(0, high * u, 0) + side * (sway + 0.35 * u * u) - _way * 0.55 * u * u


## Falling: `gone` 0 to 1 along the lane.
func _topple(gone: float, t: float) -> void:
	_whirl.visible = false
	var foot: Vector3 = MoveFx.seen_at(fighter) * Vector3(1, 0, 1)
	var axis := PackedVector3Array()
	for i: int in POINTS:
		# The back of it leaves the floor and comes along.
		axis.append(_arch(foot, lerpf(1.0, 0.62 * gone * gone, float(i) / (POINTS - 1)), gone))
	var wide: float = float(move.data.params["width"]) * 0.5
	_braid(axis, 1.0, smoothstep(0.0, 0.75, gone), wide, t)


## Along the arch from the floor by the fighter (`u` 0) to its front.
func _arch(foot: Vector3, u: float, gone: float) -> Vector3:
	var near: Vector3 = foot + _way * lerpf(AHEAD, 1.3, gone) + Vector3(0, 0.10, 0)
	var tip: Vector3 = foot + _way * lerpf(AHEAD - 0.5, _length, gone) + Vector3(0, lerpf(TALL, 0.32, pow(gone, 1.7)), 0)
	var bend: Vector3 = foot + _way * lerpf(AHEAD, _length * 0.62, gone) + Vector3(0, lerpf(TALL * 0.55, 1.7, gone), 0)
	return near.lerp(bend, u).lerp(bend.lerp(tip, u), u)


## The ribbons, wound round `axis` (its front first) `loose` times as far out
## as they go, or spread side by side across `wide` metres either way as `fan`
## goes to 1.
func _braid(axis: PackedVector3Array, loose: float, fan: float, wide: float, t: float) -> void:
	var side: Vector3 = _way.cross(Vector3.UP)
	for s: int in _ropes.size():
		var line := PackedVector3Array()
		# The middle one is straight and the rest go round it.
		var middle: bool = s == 0
		var seat: float = [0.0, -0.52, 0.50, -1.0, 1.0][s]
		for i: int in POINTS:
			var u: float = 1.0 - float(i) / (POINTS - 1)
			var run: Vector3 = (axis[maxi(i - 1, 0)] - axis[mini(i + 1, POINTS - 1)]).normalized()
			var over: Vector3 = side.cross(run).normalized()
			var a: float = u * TAU * 1.4 - t * 0.22 + s * TAU / 4.0
			var out: float = 0.0 if middle else lerpf(1.35, 0.62, smoothstep(0.0, 0.5, u)) * loose
			var wound: Vector3 = axis[i] + (side * cos(a) + over * sin(a)) * out
			if fan > 0.0:
				# Those at the sides fall a little short and a little lower.
				var k: float = clampf(i + absf(seat) * 1.6, 0.0, POINTS - 1.0)
				var low: Vector3 = axis[int(k)].lerp(axis[mini(int(k) + 1, POINTS - 1)], fposmod(k, 1.0))
				low.y *= 1.0 - 0.28 * absf(seat)
				var spread: Vector3 = low + side * (seat * wide * lerpf(0.35, 1.0, sqrt(u)) + sin(u * 6.0 - t * 0.30 + s * 1.9) * 0.26) \
					+ Vector3(0, 0.16 * sin(u * 8.0 - t * 0.35 + s * 2.3), 0)
				wound = wound.lerp(spread, fan)
			wound.y = maxf(wound.y, 0.10)
			line.append(wound)
		var thick: float = lerpf(0.84, 1.50, fan) if middle else lerpf(0.44, [0.0, 1.25, 1.20, 0.85, 0.90][s], fan)
		Bodies.along(_ropes[s], line, WaterFx.ribbon_radii(POINTS, thick, 0.30), WaterFx.tip_foam(POINTS, lerpf(0.20, 0.30, fan), 0.85), lerpf(1.0, 0.55, fan), side.lerp(Vector3.UP, fan).normalized())
