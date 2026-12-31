class_name DrawnFx
extends Node3D
## Base for an effect drawn on the effects' clock (see Stepped): it is as
## long as `drawings`, twelve to the second, and then frees itself. Subclasses
## build in _build() and change what is visible in _draw_age(age), which is
## asked for on every frame. Flat, unlit, hard-edged shapes only;
## nothing here is a soft particle.

var drawings: int = 4
## A mark of the blow itself, which passes quickly in slow motion too.
var flash: bool = false
## Not to be seen before the blow that caused it is (see Stepped.landing()).
var waits: bool = false
var _gained: float = 0.0
var _born: int = 0
var _shown: float = -1.0
var _built: bool = false


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_born = Stepped.landing() if waits else Stepped.tick()
	if not _built:
		_built = true
		_build()
	_shown = 0.0
	_draw_age(0.0)
	if waits:
		visible = Stepped.has_come(_born)


func _process(delta: float) -> void:
	if flash:
		_gained += Stepped.gained(delta)
	var age: float = Stepped.age(_born - _gained)
	if age >= drawings or Stepped.turned_back(_born - _gained):
		queue_free()
		return
	age = maxf(age, 0.0)
	if waits and Stepped.has_come(_born):
		waits = false
		visible = true
	if age != _shown:
		_shown = age
		_draw_age(age)


func _build() -> void:
	pass


func _draw_age(_age: float) -> void:
	pass


func flat(mesh: Mesh, colour: Color, at: Vector3 = Vector3.ZERO, on_top: bool = false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	var m: StandardMaterial3D = Toon.flat(colour)
	if on_top:
		m.render_priority = 1
	mi.material_override = m
	mi.position = at
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


## A seeded 0..1 number that does not change between runs.
static func rnd(a: int, b: int = 0) -> float:
	return float(hash([a, b, 77]) % 10000) / 10000.0
