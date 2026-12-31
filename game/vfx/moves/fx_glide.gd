class_name FxGlide
extends Node3D
## Slipstream: a film of water laid along the floor under a Tidewright who
## skims it, two foam lines off the edges of the feet, and a low curl of
## spray that stays at their heels.

const LONG: int = 15
const DRY: float = 4.0

var fighter: Fighter
var _path := PackedVector3Array()
var _film: MeshInstance3D
var _lines: MeshInstance3D
var _curl: MeshInstance3D
var _last_tick: int = -1
var _picture: int = -1
var _over: int = -1


static func behind(who: Fighter) -> FxGlide:
	var g := FxGlide.new()
	g.fighter = who
	return g


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_film = Paint.node(null, Paint.stroke([WaterFx.MAIN.lerp(WaterFx.LIGHT, 0.35), WaterFx.LIGHT, WaterFx.MAIN] as Array[Color], 3,
		{&"lie_flat": 1.0, &"ragged": 0.35, &"dry_from": 0.45, &"bristles": 6.0}))
	_lines = Paint.node(null, Paint.stroke([WaterFx.FOAM, Color.WHITE, WaterFx.LIGHT.lerp(WaterFx.FOAM, 0.4)] as Array[Color], 5,
		{&"lie_flat": 1.0, &"ragged": 0.4, &"dry_from": 0.4, &"bristles": 4.0}))
	_curl = WaterFx.body(12, 9.0)
	for mi: MeshInstance3D in [_film, _lines, _curl]:
		add_child(mi)


func _process(_delta: float) -> void:
	if _over < 0:
		_follow()
	if _over < 0:
		return
	var age: float = Stepped.age(_over)
	if age >= DRY or age < 0.0:
		queue_free()
		return
	for mi: MeshInstance3D in [_film, _lines, _curl]:
		(mi.material_override as ShaderMaterial).set_shader_parameter(&"wear", minf(1.0, (0.1 + age / DRY) * (2.0 if mi == _curl else 1.0)))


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
	var middle := PackedVector3Array()
	var edges: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array()]
	var curl := PackedVector3Array()
	var n: int = _path.size()
	for i: int in n:
		var k: int = n - 1 - i
		var along: Vector3 = (_path[mini(k + 1, n - 1)] - _path[maxi(k - 1, 0)]).normalized()
		var side: Vector3 = along.cross(Vector3.UP).normalized()
		var u: float = float(i) / (n - 1)
		var at: Vector3 = _path[k] * Vector3(1, 0, 1)
		middle.append(at + Vector3(0, 0.03, 0))
		for e: int in 2:
			var out: float = (0.30 + 0.16 * u + 0.05 * sin(i * 1.4 + _picture)) * (1.0 if e == 0 else -1.0)
			edges[e].append(at + side * out + Vector3(0, 0.045, 0))
		if i < 8:
			curl.append(at + side * sin(i * 0.9 + _picture * 0.8) * 0.26 - along * 0.15 + Vector3(0, 0.16 + 0.34 * sin(PI * i / 7.0), 0))
	_film.mesh = Paint.through(middle, 0.80, Vector3(0.7, 1.0, 0.5))
	_lines.mesh = Paint.many([
		{"points": edges[0], "width": 0.13, "shape": Vector3(0.4, 1.0, 0.2)},
		{"points": edges[1], "width": 0.13, "shape": Vector3(0.4, 1.0, 0.2)},
	] as Array[Dictionary])
	if curl.size() > 3:
		Bodies.along(_curl, curl, WaterFx.ribbon_radii(curl.size(), 0.20, 0.4), WaterFx.tip_foam(curl.size(), 0.4))
