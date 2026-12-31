class_name FxCobblePop
extends DrawnFx
## Mason's Three, the instant before the strike: a heel tap has knocked a
## cobble out of the floor and it hangs at hand height for one drawing, with
## a straight streak under it showing where it came from.

var element: ElementDef
var seed_value: int = 0
var _stone: Node3D
var _streak: MeshInstance3D
var _hole: MeshInstance3D


static func make(def: ElementDef, seed_number: int) -> FxCobblePop:
	var c := FxCobblePop.new()
	c.element = def
	c.seed_value = seed_number
	return c


func _build() -> void:
	drawings = 6
	_stone = EarthFx.stone(0.13, seed_value, Vector3(1, 0.85, 1.1), element)
	add_child(_stone)
	_streak = flat(FxShapes.streak(0.75, 0.12), Color(element.accent, 0.9) if element != null else Color.WHITE)
	_streak.rotation.x = -PI * 0.5
	var m: StandardMaterial3D = _streak.material_override
	m.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	_hole = flat(FxShapes.crack(seed_value, 0.28, 1.0, 5, 0.06), EarthFx.CRACK, Vector3(0, 0.025, 0))


func _draw_age(age: int) -> void:
	# One drawing in the air; the thrown cobble takes over on the next.
	_stone.visible = age == 0
	_streak.visible = age == 0
	_stone.position = Vector3(0, 0.98, 0)
	_stone.rotation = Vector3(0.6, 0.3, 0.2)
	_streak.position = Vector3(0, 0.86, 0)
	_hole.scale = Vector3.ONE * ([1.0, 1.0, 1.0, 0.9, 0.7, 0.4][age])
