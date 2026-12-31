class_name FxPalmBurst
extends DrawnFx
## Where a palm meets stone: dust driven out flat round the hand, a puff of
## it that hangs there, and a few streaks of grit thrown on ahead with the
## rock. Open in the middle, so the hand that did it is never covered.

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
	drawings = 5
	_ring = Paint.node(Paint.splash(seed_value, 9, 0.78, 0.15, Vector3.FORWARD, 78.0, 0.44),
		Paint.stroke(EarthFx.DUST_TONES, seed_value, {&"dry_from": 0.9, &"ragged": 0.0, &"bristles": 1.6, &"drag": 1.5}))
	# Ahead of the hand, against the stone's face.
	_ring.position.z = -0.20
	add_child(_ring)
	_ahead = Paint.node(Paint.splash(seed_value + 1, 6, 1.9, 0.07, Vector3.FORWARD, 20.0, 0.30),
		Paint.stroke(EarthFx.grit(), seed_value + 5, {&"dry_from": 0.9, &"ragged": 0.0, &"bristles": 1.6, &"drag": 1.5}))
	add_child(_ahead)
	var puff: FxDust = FxDust.make(0.42, seed_value + 9)
	puff.airborne = true
	puff.position.z = -0.10
	add_child(puff)


func _draw_age(age: float) -> void:
	_ring.scale = Vector3.ONE * Stepped.along([0.70, 1.12, 1.34, 1.42], age)
	_ahead.scale = Vector3(1.0, 1.0, Stepped.along([0.70, 1.15, 1.40, 1.50], age))
	for mi: MeshInstance3D in [_ring, _ahead]:
		mi.visible = age < 4
		(mi.material_override as ShaderMaterial).set_shader_parameter(&"wear", Stepped.along([0.0, 0.10, 0.45, 0.85], age))
