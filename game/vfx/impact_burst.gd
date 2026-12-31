class_name ImpactBurst
extends Node3D
## A painted impact: ragged spikes thrown out from the blow, pale paint in
## front, the element's colours longer and darker behind it, and open in the
## middle, so whoever was hit can still be seen; crumbs of paint flying ahead
## of them; and for one drawing a small spark on the spot. It faces the
## camera and is gone after four drawings. No white-out, no soft particles.

const GROW: Array[float] = [0.62, 1.0, 1.14, 1.20]
const WEAR: Array[float] = [0.0, 0.08, 0.42, 0.80]
## Where the crumbs are on each drawing, as a multiple of the burst's size.
const THROW: Array[float] = [0.55, 1.0, 1.34, 1.56]
const SPARK := Color("fff3d2")
## How long a stroke is at size 1, so that the burst's reach on its biggest
## drawing is VfxDirector.STAR_REACH.
const LONG: float = 0.75

var _born: int = 0
var _shown: float = -1.0
var _size: float = 1.0
var _layers: Array[MeshInstance3D] = []
var _crumbs: MeshInstance3D
var _spark: MeshInstance3D


static func make(at: Vector3, size: float, first: Color, second: Color, points: int = 7) -> ImpactBurst:
	var b := ImpactBurst.new()
	b.position = at
	b._size = size
	var own: int = int(absf(at.x) * 53.0 + absf(at.z) * 37.0 + size * 11.0)
	var deep: Color = Toon.shadow_of(second).darkened(0.22)
	var under: Array[Color] = [deep, deep.lerp(second, 0.35), deep.darkened(0.25)]
	var body: Array[Color] = [second, second.lerp(first, 0.6), deep]
	var over: Array[Color] = [SPARK.lerp(first, 0.10), SPARK, first]
	b._layer(Paint.splash(own, points + 2, LONG * 1.08, 0.20, Vector3.BACK, 90.0, 0.40, 1.0), under, own, 0.50)
	b._layer(Paint.splash(own, points + 2, LONG, 0.13, Vector3.BACK, 90.0, 0.42, 1.0), body, own + 5, 0.53)
	b._layer(Paint.splash(own + 2, points + 5, LONG * 0.80, 0.15, Vector3.BACK, 90.0, 0.42, 1.0), over, own + 9, 0.56)
	b._crumbs = Paint.node(_crumb_ring(posmod(own, 3), points + 5), Paint.stroke(body, own + 2, {&"dry_from": 0.9, &"ragged": 0.3, &"bristles": 2.0, &"forward": 0.5}))
	b.add_child(b._crumbs)
	b._spark = MeshInstance3D.new()
	b._spark.mesh = Shapes.star(points, 0.10, 0.30)
	var pale: StandardMaterial3D = Toon.flat(SPARK)
	pale.no_depth_test = true
	pale.render_priority = 1
	b._spark.material_override = pale
	b._spark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	b.add_child(b._spark)
	return b


func _layer(mesh: ArrayMesh, tones: Array[Color], own: int, forward: float) -> void:
	var mi: MeshInstance3D = Paint.node(mesh, Paint.stroke(tones, own,
		{&"dry_from": 0.55, &"ragged": 0.38, &"bristles": 4.0, &"drag": 3.0, &"forward": forward}))
	add_child(mi)
	_layers.append(mi)


static var _crumb_kept: Dictionary[int, ArrayMesh] = {}


## Short dabs on a circle of radius one, each pointing outward.
static func _crumb_ring(variant: int, count: int) -> ArrayMesh:
	var key: int = variant * 100 + count
	if not _crumb_kept.has(key):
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
	_born = Stepped.tick()
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_show(0)


func _process(_delta: float) -> void:
	var age: float = Stepped.age(_born)
	if age >= GROW.size() or age < 0:
		queue_free()
		return
	_face()
	if age != _shown:
		_show(age)


func _face() -> void:
	var cam: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam != null:
		global_basis = cam.global_basis


func _show(age: float) -> void:
	_shown = age
	_face()
	for i: int in _layers.size():
		_layers[i].scale = Vector3.ONE * _size * Stepped.along(GROW, age)
		_layers[i].rotation.z = 0.12 * age * (1.0 if i % 2 == 0 else -1.0)
		(_layers[i].material_override as ShaderMaterial).set_shader_parameter(&"wear", Stepped.along(WEAR, age))
	_crumbs.scale = Vector3.ONE * _size * Stepped.along(THROW, age)
	(_crumbs.material_override as ShaderMaterial).set_shader_parameter(&"wear", Stepped.along(WEAR, age) * 0.6)
	_spark.visible = age < 1.0
	_spark.scale = Vector3.ONE * _size
