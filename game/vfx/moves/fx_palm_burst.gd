class_name FxPalmBurst
extends DrawnFx
## Where a palm meets stone: dust driven out flat round the hand, and a few
## streaks of grit thrown on ahead with the rock. Open in the middle, so the
## hand that did it is never covered.

var element: ElementDef
var seed_value: int = 0
var _ring: MeshInstance3D
var _ahead: MeshInstance3D


static func make(def: ElementDef, seed_number: int) -> FxPalmBurst:
	var b := FxPalmBurst.new()
	b.element = def
	b.seed_value = seed_number
	return b


func _build() -> void:
	drawings = 3
	_ring = Paint.node(Paint.splash(seed_value, 13, 0.66, 0.085, Vector3.FORWARD, 74.0, 0.46),
		Paint.stroke(EarthFx.DUST_TONES, seed_value, {&"dry_from": 0.45, &"bristles": 4.0, &"drag": 3.0}))
	# Ahead of the hand, against the stone's face.
	_ring.position.z = -0.20
	add_child(_ring)
	_ahead = Paint.node(Paint.splash(seed_value + 1, 5, 1.5, 0.08, Vector3.FORWARD, 24.0, 0.30),
		Paint.stroke(EarthFx.grit(), seed_value + 5, {&"dry_from": 0.30, &"bristles": 4.0, &"drag": 3.0}))
	add_child(_ahead)


func _draw_age(age: float) -> void:
	_ring.scale = Vector3.ONE * Stepped.along([0.72, 1.12, 1.34], age)
	_ahead.scale = Vector3.ONE * Stepped.along([0.75, 1.15, 1.40], age)
	for mi: MeshInstance3D in [_ring, _ahead]:
		(mi.material_override as ShaderMaterial).set_shader_parameter(&"wear", Stepped.along([0.0, 0.16, 0.58], age))
