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
	_stone = EarthFx.stone(FxCobbleTrail.COBBLE, seed_value, Vector3(1, 0.85, 1.1))
	add_child(_stone)
	_streak = Paint.node(streak(seed_value), Paint.stroke(EarthFx.DUST_TONES, seed_value, Paint.CLEAN))
	add_child(_streak)
	add_child(FxCrack.make(0.42, seed_value, element))


## A few thin lines straight up under it: it came out of there fast.
static func streak(any_seed: int) -> ArrayMesh:
	var v: int = posmod(any_seed, Paint.VARIANTS)
	return Paint.once("cobble pop %d" % v, func() -> Array[Dictionary]:
		var lines: Array[Dictionary] = []
		for i: int in 5:
			var a: float = TAU * (i + 0.6 * rnd(v, i)) / 5.0
			var foot: Vector3 = Vector3(cos(a), 0.0, sin(a)) * FxCobbleTrail.COBBLE * (0.45 + 0.5 * rnd(v, i + 10))
			var top: float = 0.62 + 0.30 * rnd(v, i + 20)
			var low: float = 0.04 + 0.30 * rnd(v, i + 30)
			lines.append({"points": PackedVector3Array([foot + Vector3(0, top, 0), foot + Vector3(0, low, 0)]), "width": 0.022 + 0.030 * rnd(v, i + 40), "shape": Paint.LEAF})
		return lines)


func _draw_age(age: float) -> void:
	# One drawing in the air; the thrown cobble takes over on the next.
	_stone.visible = age < 1.0
	_streak.visible = age < 3
	(_streak.material_override as ShaderMaterial).set_shader_parameter(&"full", Stepped.along([1.0, 0.7, 0.35, 0.1], age))


## Up out of the hole in two ticks, and it hangs there turning.
func _flow(age: float) -> void:
	_stone.position.y = Stepped.curve([0.45, 1.07, 1.03, 1.02], age * 3.0)
	_stone.rotation = Vector3(0.6 + age * 0.5, 0.3 + age * 0.35, 0.2)
