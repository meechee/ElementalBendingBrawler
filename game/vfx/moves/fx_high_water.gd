class_name FxHighWater
extends Node3D
## High Water: a twisting column drawn up out of the floor in front of the
## Tidewright while they circle, that stands a moment and then topples the
## length of the lane. It is drawn from the move itself, so it is always
## exactly where the rules have it, and it falls apart if the move is broken.

const POINTS: int = 16
const TALL: float = 5.0
## Metres in front of the fighter it stands.
const AHEAD: float = 1.7
const COLLAPSE: float = 4.0

var fighter: Fighter
var move: MoveBehaviour
var _body: MeshInstance3D
var _strands: Array[MeshInstance3D] = []
var _whirl: MeshInstance3D
var _picture: int = -1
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
	_body = WaterFx.body(11, 7.0)
	add_child(_body)
	for i: int in 3:
		var s: MeshInstance3D = WaterFx.body(20 + i, 9.0)
		add_child(s)
		_strands.append(s)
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
		for mi: MeshInstance3D in _strands + [_body]:
			WaterFx.wear(mi, gone)
			mi.position.y = -0.10 * age * age
		(_whirl.material_override as ShaderMaterial).set_shader_parameter(&"wear", gone)
		return
	var t: int = move.t
	var up: int = move.data.startup
	if t < up:
		_way = Vector3(fighter.facing.x, 0, fighter.facing.y)
		_stand(clampf(float(t - 6) / (up - 10), 0.0, 1.0), t)
		return
	var hangs: int = int(move.data.params["hangs"])
	var falls: float = float(move.data.params["falls"])
	_length = move.call(&"lane")
	_topple(clampf((t - up - hangs) / falls, 0.0, 1.0), t)


## Rising: `grown` 0 to 1.
func _stand(grown: float, t: int) -> void:
	var foot: Vector3 = fighter.pos * Vector3(1, 0, 1) + _way * AHEAD
	_whirl.position = foot + Vector3(0, 0.04, 0)
	_whirl.rotation.y = -t * 0.16
	_whirl.scale = Vector3.ONE * lerpf(1.5, 0.95, grown)
	if grown <= 0.02:
		return
	var high: float = TALL * (1.0 - pow(1.0 - grown, 1.8))
	var line := PackedVector3Array()
	var radii := PackedFloat32Array()
	var foam := PackedFloat32Array()
	for i: int in POINTS:
		var u: float = 1.0 - float(i) / (POINTS - 1)
		line.append(_column_at(foot, u, high, t))
		radii.append(lerpf(0.86, 0.46, smoothstep(0.0, 0.35, u)) * lerpf(0.55, 1.0, grown) * (1.0 + 0.55 * smoothstep(0.75, 1.0, u) * grown) * (1.0 if i > 0 else 0.45))
		foam.append(0.9 * smoothstep(0.82, 0.97, u) + 0.55 * (1.0 - smoothstep(0.0, 0.10, u)))
	Bodies.along(_body, line, radii, foam, 1.0, _way)
	for s: int in _strands.size():
		var wound := PackedVector3Array()
		for i: int in POINTS:
			var u: float = 1.0 - float(i) / (POINTS - 1)
			var a: float = u * TAU * 1.5 - t * 0.22 + s * TAU / 3.0
			var off: float = lerpf(1.45, 0.66, smoothstep(0.0, 0.5, u)) * lerpf(1.3, 1.0, grown)
			wound.append(_column_at(foot, u * 0.92, high, t) + Vector3(cos(a), 0, sin(a)) * off)
		Bodies.along(_strands[s], wound, WaterFx.ribbon_radii(POINTS, 0.34, 0.5), WaterFx.tip_foam(POINTS, 0.30, 0.8), 1.0, Vector3.UP)


func _column_at(foot: Vector3, u: float, high: float, t: int) -> Vector3:
	var side: Vector3 = _way.cross(Vector3.UP)
	var sway: float = sin(u * 3.6 - t * 0.13) * 0.26 * u
	return foot + Vector3(0, high * u, 0) + side * (sway + 0.35 * u * u) - _way * 0.55 * u * u


## Falling: `gone` 0 to 1 along the lane.
func _topple(gone: float, t: int) -> void:
	var foot: Vector3 = fighter.pos * Vector3(1, 0, 1)
	var side: Vector3 = _way.cross(Vector3.UP)
	var near: Vector3 = foot + _way * lerpf(AHEAD, 1.1, gone) + Vector3(0, 0.12, 0)
	var tip: Vector3 = foot + _way * lerpf(AHEAD + 0.4, _length, gone) + Vector3(0, lerpf(TALL * 1.02, 0.42, pow(gone, 1.7)), 0)
	var bend: Vector3 = foot + _way * lerpf(AHEAD - 0.4, _length * 0.55, gone) + Vector3(0, lerpf(TALL * 0.72, 1.9, gone), 0)
	var wide: float = float(move.data.params["width"]) * 0.5
	# It spreads as it comes down: flat against the ground, wide across it.
	var low: float = lerpf(1.0, 0.55, gone)
	var line := PackedVector3Array()
	var radii := PackedFloat32Array()
	var foam := PackedFloat32Array()
	for i: int in POINTS:
		var u: float = 1.0 - float(i) / (POINTS - 1)
		var at: Vector3 = near.lerp(bend, u).lerp(bend.lerp(tip, u), u)
		line.append(at + side * sin(u * 5.0 - t * 0.3) * 0.18 * u)
		radii.append(lerpf(0.75, wide * 0.92, gone) * lerpf(0.75, 1.12, smoothstep(0.1, 0.85, u)) * (0.7 if i == 0 else 1.0) * low)
		foam.append(0.95 * smoothstep(0.80, 0.95, u) + 0.18 * gone)
	Bodies.along(_body, line, radii, foam, 1.0 / low, side)
	for s: int in _strands.size():
		var wound := PackedVector3Array()
		for i: int in POINTS:
			var a: float = float(i) * 0.55 + t * 0.35 + s * TAU / 3.0
			var k: int = mini(i + 1, POINTS - 1)
			wound.append(line[k] + (side * cos(a) + Vector3.UP * sin(a) * lerpf(1.0, 0.6, gone)) * radii[k] / low * 1.18)
		Bodies.along(_strands[s], wound, WaterFx.ribbon_radii(POINTS, 0.36, 0.4), WaterFx.tip_foam(POINTS, 0.45, 0.85), 1.0, side)
	_whirl.visible = false
