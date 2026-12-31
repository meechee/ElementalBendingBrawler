class_name FxStreaks
extends DrawnFx
## The way a blow went: a few hard strokes shot out of the far side of
## whoever was hit, along the blow. The star says that it landed; these say
## where the force is going, a moment before the body follows it.

var way := Vector3.FORWARD
var size: float = 1.0
var tones: Array[Color] = []
var seed_value: int = 0
var _strokes: MeshInstance3D


static func make(direction: Vector3, how_big: float, paints: Array[Color], seed_number: int) -> FxStreaks:
	var s := FxStreaks.new()
	s.way = direction.normalized() if direction.length() > 0.01 else Vector3.FORWARD
	s.size = how_big
	s.tones = paints
	s.seed_value = seed_number
	return s


func _build() -> void:
	drawings = 4
	var count: int = 4 + int(size * 4.0)
	_strokes = Paint.node(Paint.splash(seed_value, count, 1.4, 0.075, Vector3.FORWARD, 17.0, 0.34),
		Paint.stroke(tones, seed_value, {&"dry_from": 0.35, &"ragged": 0.45, &"bristles": 4.0, &"drag": 4.0, &"forward": 0.3}))
	_strokes.basis = Basis.looking_at(way, Vector3.UP if absf(way.y) < 0.95 else Vector3.RIGHT)
	add_child(_strokes)


func _draw_age(age: float) -> void:
	_strokes.scale = Vector3(1.0, 1.0, Stepped.along([0.70, 1.0, 1.12, 1.18], age)) * size
	_strokes.position = way * size * Stepped.along([-0.1, 0.35, 0.60, 0.72], age)
	(_strokes.material_override as ShaderMaterial).set_shader_parameter(&"wear", Stepped.along([0.0, 0.12, 0.50, 0.92], age))
