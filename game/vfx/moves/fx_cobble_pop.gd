class_name FxCobblePop
extends DrawnFx
## Mason's Three, the instant before the strike: a heel has knocked a cobble
## out of the floor. It goes up out of its hole and is struck at the top of
## its way, on the end of its own dust. The thrown one starts there, and is
## the same stone (see earth_cobble.gd). If nobody strikes it, it falls back.

## Ticks from the stamp to the strike, and how high it gets in them.
const RISES: float = 5.0
const TOP: float = Fighter.CHEST - FxCobbleTrail.LOW

var element: ElementDef
var seed_value: int = 0
## Whose it is, which side of them it comes up on, and how big it is.
var slot: int = -1
var side: float = 0.0
var size: float = FxCobbleTrail.COBBLE
var _stone: Node3D
var _struck: bool = false
var _streak: MeshInstance3D


static func make(def: ElementDef, seed_number: int) -> FxCobblePop:
	var c := FxCobblePop.new()
	c.element = def
	c.seed_value = seed_number
	return c


## One cobble. The same number is the same stone.
static func cobble(radius: float, any_seed: int) -> Node3D:
	return EarthFx.stone(radius, any_seed, Vector3(1, 0.84, 1.1))


## How it lies in the air, `ticks` after the stamp.
static func turned(ticks: float) -> Vector3:
	return Vector3(0.6 + ticks * 0.10, 0.3 + ticks * 0.07, 0.2)


## The cobble this fighter has last knocked up on that side, or null.
static func last_of(root: Node3D, whose: int, which_side: float) -> FxCobblePop:
	var last: FxCobblePop = null
	for child: Node in (root.get_children() if root != null else []):
		var pop: FxCobblePop = child as FxCobblePop
		if pop != null and pop.slot == whose and pop.side == which_side and (last == null or pop._born > last._born):
			last = pop
	return last


## The thrown cobble takes over from here on.
func strike() -> void:
	_struck = true
	if _stone != null:
		_stone.visible = false


func _build() -> void:
	drawings = 3
	_stone = cobble(size, seed_value)
	add_child(_stone)
	_streak = Paint.node(streak(seed_value), Paint.stroke(EarthFx.DUST_TONES, seed_value, Paint.CLEAN))
	add_child(_streak)


## A few thin lines straight up under it: it came out of there fast.
static func streak(any_seed: int) -> ArrayMesh:
	var v: int = posmod(any_seed, Paint.VARIANTS)
	return Paint.once("cobble pop %d" % v, func() -> Array[Dictionary]:
		var lines: Array[Dictionary] = []
		for i: int in 5:
			var a: float = TAU * (i + 0.6 * rnd(v, i)) / 5.0
			var foot: Vector3 = Vector3(cos(a), 0.0, sin(a)) * FxCobbleTrail.COBBLE * (0.45 + 0.5 * rnd(v, i + 10))
			var top: float = TOP - FxCobbleTrail.COBBLE - 0.28 * rnd(v, i + 20)
			var low: float = 0.04 + 0.30 * rnd(v, i + 30)
			lines.append({"points": PackedVector3Array([foot + Vector3(0, top, 0), foot + Vector3(0, low, 0)]), "width": 0.022 + 0.030 * rnd(v, i + 40), "shape": Paint.LEAF})
		return lines)


func _draw_age(age: float) -> void:
	var ticks: float = age * Sim.POSE_TICKS
	# Thrown up, so it is slower the higher it gets.
	var up: float = 1.0 - pow(1.0 - ticks / RISES, 2.0)
	_stone.visible = not _struck and up > -0.3
	_stone.position.y = TOP * up
	_stone.rotation = turned(ticks)
	# Its dust reaches as high as it did, and thins to nothing after it.
	var reached: float = up if ticks < RISES else 1.0
	_streak.visible = reached > 0.2
	_streak.scale.y = maxf(reached, 0.01)
	(_streak.material_override as ShaderMaterial).set_shader_parameter(&"full", Stepped.along([1.0, 0.8, 0.3, 0.0], age))
