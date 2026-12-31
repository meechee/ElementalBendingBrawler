class_name FxRush
extends Node3D
## Air torn open behind a dash: strokes laid along the way the body really
## went, one at the head, one at the chest and one at the knee, as long as
## the last few steps. They dry out where they lie once the dash is over.

const HEIGHTS: Array[float] = [1.50, 1.02, 0.46]
const ASIDE: Array[float] = [0.10, -0.24, 0.20]
const WIDE: Array[float] = [0.07, 0.13, 0.10]
## Ticks of travel a stroke is long, and drawings it takes to dry.
const LONG: int = 9
const DRY: float = 3.0

var fighter: Fighter
var tones: Array[Color] = []
var _path := PackedVector3Array()
var _strokes: Array[MeshInstance3D] = []
var _last_tick: int = -1
var _picture: int = -1
var _over: int = -1


static func behind(who: Fighter, paints: Array[Color]) -> FxRush:
	var r := FxRush.new()
	r.fighter = who
	r.tones = paints
	return r


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	for i: int in HEIGHTS.size():
		var mi: MeshInstance3D = Paint.node(null, Paint.stroke(tones, i * 17 + 3,
			{&"dry_from": 0.10, &"ragged": 0.6, &"bristles": 4.0, &"drag": 5.0}))
		add_child(mi)
		_strokes.append(mi)
	_follow()


func _process(_delta: float) -> void:
	if _over < 0:
		_follow()
	if _over < 0:
		return
	var age: float = Stepped.age(_over)
	if age >= DRY or age < 0.0:
		queue_free()
		return
	for mi: MeshInstance3D in _strokes:
		(mi.material_override as ShaderMaterial).set_shader_parameter(&"wear", 0.15 + 0.85 * age / DRY)


func _follow() -> void:
	if fighter == null or not is_instance_valid(fighter):
		queue_free()
		return
	var now: int = Stepped.tick()
	if now == _last_tick:
		return
	_last_tick = now
	if fighter.current_slot != Sim.SLOT_MOBILITY or fighter.is_knocked_out():
		_over = now
		return
	_path.append(fighter.pos)
	if _path.size() > LONG:
		_path.remove_at(0)
	if Stepped.picture() == _picture or _path.size() < 3 or _path[0].distance_to(_path[-1]) < 0.4:
		return
	_picture = Stepped.picture()
	var along: Vector3 = (_path[-1] - _path[0]).normalized()
	var side: Vector3 = along.cross(Vector3.UP).normalized() if absf(along.y) < 0.95 else Vector3.RIGHT
	for i: int in _strokes.size():
		var points := PackedVector3Array()
		# Head first, and starting a little behind the back.
		for k: int in range(_path.size() - 1, -1, -1):
			points.append(_path[k] - along * 0.35 + side * ASIDE[i] + Vector3(0, HEIGHTS[i], 0))
		_strokes[i].mesh = Paint.through(points, WIDE[i], Vector3(0.0, 1.0, 0.2))
		(_strokes[i].material_override as ShaderMaterial).set_shader_parameter(&"seed", float((_picture * 5 + i * 3) % 41))
