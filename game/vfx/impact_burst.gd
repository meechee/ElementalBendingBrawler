class_name ImpactBurst
extends Node3D
## A painted impact: clean pointed strokes thrown out from the blow, pale
## ones in front, the element's colour longer behind them with a dark edge,
## and open in the middle, so whoever was hit can still be seen; crumbs of
## paint flying ahead of them; and for one drawing a small spark on the spot.
## The strokes run outwards, get thin and are gone after three drawings, the
## crumbs after four. It faces the camera. No white-out, no soft particles.

const GROW: Array[float] = [0.62, 1.0, 1.14, 1.20]
const FULL: Array[float] = [1.0, 0.85, 0.42, 0.0]
## Where the crumbs are on each drawing, as a multiple of the burst's size.
const THROW: Array[float] = [0.55, 1.0, 1.34, 1.56]
const SPARK := Color("fff3d2")
## How long a stroke is at size 1, so that the burst's reach on its biggest
## drawing is VfxDirector.STAR_REACH.
const LONG: float = 0.75
## It is drawn this far in front of the spot, towards the camera (metres), or the
## body that was hit would hide it. Not further: whoever stands between it and
## the camera has to hide it, or the hit seems to be on them.
const NEARER: float = 0.45

var _born: int = 0
var _gained: float = 0.0
var _shown: float = -1.0
var _size: float = 1.0
var _nearer: float = NEARER
var _layers: Array[MeshInstance3D] = []
var _crumbs: MeshInstance3D
var _spark: MeshInstance3D


static func make(at: Vector3, size: float, first: Color, second: Color, points: int = 7, nearer: float = NEARER) -> ImpactBurst:
	var b := ImpactBurst.new()
	b.position = at
	b._size = size
	b._nearer = nearer
	var own: int = int(absf(at.x) * 53.0 + absf(at.z) * 37.0 + size * 11.0)
	var deep: Color = second.darkened(0.42)
	var under: Array[Color] = [deep, deep.lerp(second, 0.35), deep.darkened(0.25)]
	var body: Array[Color] = [second, second.lerp(first, 0.6), deep]
	var over: Array[Color] = [SPARK.lerp(first, 0.10), SPARK, first]
	b._layer(Paint.splash(own, points + 3, LONG * 1.06, 0.15, Vector3.BACK, 90.0, 0.34, 1.0, Paint.LEAF), under, own, nearer)
	b._layer(Paint.splash(own, points + 3, LONG, 0.10, Vector3.BACK, 90.0, 0.37, 1.0, Paint.LEAF), body, own + 5, nearer + 0.03)
	b._layer(Paint.splash(own + 2, points + 4, LONG * 0.82, 0.08, Vector3.BACK, 90.0, 0.40, 1.0, Paint.LEAF), over, own + 9, nearer + 0.06)
	b._crumbs = Paint.node(crumb_ring(posmod(own, CRUMBS), points + 5), Paint.stroke(body, own + 2, Paint.CLEAN.merged({&"forward": nearer})))
	b.add_child(b._crumbs)
	b._spark = MeshInstance3D.new()
	b._spark.mesh = Shapes.star(points, 0.07, 0.26)
	var pale: StandardMaterial3D = Toon.flat(SPARK)
	pale.render_priority = 1
	b._spark.material_override = pale
	b._spark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	b.add_child(b._spark)
	return b


func _layer(mesh: ArrayMesh, tones: Array[Color], own: int, forward: float) -> void:
	var mi: MeshInstance3D = Paint.node(mesh, Paint.stroke(tones, own, Paint.CLEAN.merged({&"forward": forward})))
	add_child(mi)
	_layers.append(mi)


## How many different rings of crumbs there are of each number.
const CRUMBS: int = 3
static var _crumb_kept: Dictionary[int, ArrayMesh] = {}


static func kept() -> int:
	return _crumb_kept.size()


## Short dabs on a circle of radius one, each pointing outward.
static func crumb_ring(variant: int, count: int) -> ArrayMesh:
	var key: int = variant * 100 + count
	if not _crumb_kept.has(key):
		BrushStock.note(&"crumbs", [count])
		var dabs: Array[Dictionary] = []
		for i: int in count:
			var a: float = TAU * (i + 0.8 * DrawnFx.rnd(variant, i + 200)) / count
			var out := Vector3(cos(a), sin(a), 0.0)
			var from: float = 0.70 + 0.30 * DrawnFx.rnd(variant, i + 220)
			var long: float = 0.05 + 0.13 * DrawnFx.rnd(variant, i + 240)
			dabs.append({"points": PackedVector3Array([out * from, out * (from + long)]),
				"width": 0.035 + 0.045 * DrawnFx.rnd(variant, i + 260), "shape": Vector3(0.4, 1.0, 0.1)})
		_crumb_kept[key] = Paint.many(dabs)
	return _crumb_kept[key]


func _ready() -> void:
	_born = Stepped.landing()
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	visible = Stepped.has_come(_born)
	_show(0)


func _process(delta: float) -> void:
	_gained += Stepped.gained(delta)
	var age: float = Stepped.age(_born - _gained)
	if age >= GROW.size() or Stepped.turned_back(_born - _gained):
		queue_free()
		return
	age = maxf(age, 0.0)
	visible = Stepped.has_come(_born)
	_face()
	if age != _shown:
		_show(age)


func _face() -> void:
	var cam: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam == null:
		return
	global_basis = cam.global_basis
	# Brought nearer like the strokes, and made smaller by as much, so that it
	# takes up the same room in the picture.
	var off: float = maxf(cam.global_position.distance_to(global_position), 0.5)
	var share: float = maxf(1.0 - (_nearer + 0.08) / off, 0.25)
	_spark.position = to_local(cam.global_position) * (1.0 - share)
	_spark.scale = Vector3.ONE * _size * share * maxf(1.0 - maxf(_shown, 0.0), 0.01)


func _show(age: float) -> void:
	_shown = age
	_face()
	for i: int in _layers.size():
		_layers[i].visible = age < 3.0
		_layers[i].scale = Vector3.ONE * _size * Stepped.along(GROW, age)
		_layers[i].rotation.z = 0.12 * age * (1.0 if i % 2 == 0 else -1.0)
		(_layers[i].material_override as ShaderMaterial).set_shader_parameter(&"full", Stepped.along(FULL, age))
	_crumbs.scale = Vector3.ONE * _size * Stepped.along(THROW, age)
	(_crumbs.material_override as ShaderMaterial).set_shader_parameter(&"full", Stepped.along([1.0, 0.9, 0.65, 0.4, 0.0], age))
	_spark.visible = age < 1.0
