class_name FxMiss
extends DrawnFx
## A blow that passed: one thin stroke bent round whoever slipped it, on the
## side it came from. Pale and quick, so it never reads as a hit.

var from := Vector3.FORWARD
var tones: Array[Color] = []
var seed_value: int = 0
var _stroke: MeshInstance3D


static func make(towards_the_blow: Vector3, paints: Array[Color], seed_number: int) -> FxMiss:
	var m := FxMiss.new()
	m.from = Vector3(towards_the_blow.x, 0.0, towards_the_blow.z)
	m.tones = paints
	m.seed_value = seed_number
	return m


func _build() -> void:
	drawings = 4
	var hand: float = 1.0 if seed_value % 2 == 0 else -1.0
	var arc: PackedVector3Array = Paint.arc(0.80, -70.0 * hand, 150.0 * hand, 14, -0.25, 0.35)
	_stroke = Paint.node(Paint.through(arc, 0.09, Vector3(0.0, 1.0, 0.0)),
		Paint.stroke(tones, seed_value, {&"dry_from": 0.3, &"ragged": 0.4, &"bristles": 3.0, &"drag": 4.0}))
	if from.length_squared() > 0.001:
		_stroke.basis = Basis.looking_at(from.normalized())
	add_child(_stroke)


func _draw_age(age: float) -> void:
	_stroke.scale = Vector3.ONE * Stepped.along([0.85, 1.05, 1.18, 1.26], age) * maxf(Stepped.opens(_born, 3.0), 0.05)
	(_stroke.material_override as ShaderMaterial).set_shader_parameter(&"wear", Stepped.along([0.0, 0.18, 0.50, 0.80, 1.0], age))
