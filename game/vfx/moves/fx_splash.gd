class_name FxSplash
extends DrawnFx
## Water breaking on something: a crown of drops thrown up and out, a ring
## that spreads on the floor, and a sheet that falls back. `way` leans it.

const OUT: Array[float] = [0.45, 0.95, 1.20, 1.32, 1.36]
const WEAR: Array[float] = [0.0, 0.05, 0.30, 0.62, 0.95]

var size: float = 1.0
var seed_value: int = 0
var way := Vector3.UP
## On the floor it spreads in rings; in the air there is only the crown.
var on_floor: bool = true
var _crown: MeshInstance3D
var _bowl: MeshInstance3D
var _rings: MeshInstance3D


static func make(big: float, seed_number: int, towards: Vector3 = Vector3.UP, floor_too: bool = true) -> FxSplash:
	var s := FxSplash.new()
	s.size = big
	s.seed_value = seed_number
	s.way = towards.normalized()
	s.on_floor = floor_too
	return s


func _build() -> void:
	drawings = OUT.size()
	var lean: Vector3 = (way * 0.9 + Vector3.UP * 0.8).normalized() if way != Vector3.UP else Vector3.UP
	_crown = Paint.node(Paint.splash(seed_value, 13, 1.15, 0.15, lean, 58.0, 0.18),
		Paint.stroke(WaterFx.SPRAY, seed_value, {&"dry_from": 0.6, &"ragged": 0.35, &"bristles": 4.0}))
	add_child(_crown)
	_bowl = WaterFx.body(seed_value, 3.0)
	add_child(_bowl)
	if not on_floor:
		return
	_rings = Paint.node(Paint.many([
		{"points": Paint.arc(0.62, 360.0 * rnd(seed_value, 1), 250.0), "width": 0.11, "shape": Vector3(0.1, 1.0, 0.2)},
		{"points": Paint.arc(0.95, 360.0 * rnd(seed_value, 2), 190.0), "width": 0.09, "shape": Vector3(0.1, 1.0, 0.2)},
		{"points": Paint.arc(1.25, 360.0 * rnd(seed_value, 3), 140.0), "width": 0.07, "shape": Vector3(0.1, 1.0, 0.2)},
	] as Array[Dictionary]), Paint.stroke(WaterFx.FILM, seed_value + 2, {&"lie_flat": 1.0, &"ragged": 0.4, &"dry_from": 0.5}))
	_rings.position.y = 0.03
	add_child(_rings)


func _draw_age(age: float) -> void:
	var out: float = Stepped.along(OUT, age)
	_crown.scale = Vector3.ONE * size * out
	(_crown.material_override as ShaderMaterial).set_shader_parameter(&"wear", Stepped.along(WEAR, age))
	# The bowl it stands up in, open at the top and leaning the way it went.
	var rows: Array[PackedVector3Array] = []
	var high: float = Stepped.along([0.30, 0.55, 0.42, 0.20, 0.06], age)
	for r: int in 4:
		var row := PackedVector3Array()
		var u: float = 1.0 - r / 3.0
		for i: int in 15:
			var a: float = TAU * i / 14
			var bump: float = 1.0 + 0.35 * u * sin(i * 2.4 + seed_value)
			var wide: float = (0.26 + 0.34 * u * u) * out
			row.append(Vector3(cos(a) * wide, high * u * bump, sin(a) * wide) * size + Vector3(way.x, 0, way.z) * u * 0.35 * out * size)
		rows.append(row)
	_bowl.mesh = Bodies.sheet(rows, PackedFloat32Array([0.95, 0.45, 0.1, 0.0]))
	WaterFx.wear(_bowl, Stepped.along([0.0, 0.05, 0.35, 0.75, 1.0], age))
	if _rings != null:
		_rings.scale = Vector3.ONE * size * lerpf(0.5, 1.15, clampf(age / 3.0, 0.0, 1.0))
		(_rings.material_override as ShaderMaterial).set_shader_parameter(&"wear", clampf(age / 5.0, 0.0, 1.0))
