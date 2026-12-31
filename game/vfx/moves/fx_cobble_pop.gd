class_name FxCobblePop
extends DrawnFx
## Mason's Three, the instant before the strike: a heel has knocked a cobble
## out of the floor. It hangs at hand height for one drawing on the end of
## its own dust, over the hole it left.

var element: ElementDef
var seed_value: int = 0
var _stone: Node3D
var _streak: MeshInstance3D


static func make(def: ElementDef, seed_number: int) -> FxCobblePop:
	var c := FxCobblePop.new()
	c.element = def
	c.seed_value = seed_number
	return c


func _build() -> void:
	drawings = 6
	_stone = EarthFx.stone(FxCobbleTrail.COBBLE, seed_value, Vector3(1, 0.85, 1.1), element)
	add_child(_stone)
	_streak = Paint.node(Paint.through(PackedVector3Array([Vector3(0, 1.02, 0), Vector3(0.04, 0.55, 0), Vector3(0, 0.02, 0)]), 0.17, Vector3(0.7, 1.0, 1.0)),
		Paint.stroke(EarthFx.DUST_TONES, seed_value, {&"dry_from": 0.25, &"bristles": 5.0, &"drag": 3.0}))
	add_child(_streak)
	add_child(FxCrack.make(0.42, seed_value, element))


func _draw_age(age: float) -> void:
	# One drawing in the air; the thrown cobble takes over on the next.
	_stone.visible = age < 1.0
	_stone.position = Vector3(0, 1.02, 0)
	_stone.rotation = Vector3(0.6, 0.3, 0.2)
	_streak.visible = age < 3
	(_streak.material_override as ShaderMaterial).set_shader_parameter(&"wear", Stepped.along([0.0, 0.35, 0.70, 1.0, 1.0, 1.0], age))
