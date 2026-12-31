extends SwingEffect
## Bellows Combo: flame let out of the fist, or off the foot for the kick
## that ends it. A flat wedge as long as the blow reaches, two shorter
## tongues that peel off its sides, and a heart that burns out first. It
## leaves the hand, runs on to its tip and is gone.

## How far out the tip is, by drawing, as a share of the reach.
const OUT: Array[float] = [0.62, 1.0, 1.10, 1.16]
## Where the root is, the same way: it lets go of the hand and follows.
const LET_GO: Array[float] = [0.0, 0.06, 0.34, 0.62]
const WEAR: Array[float] = [0.0, 0.10, 0.48, 0.86]
## The tongues at the sides: turn (degrees), length and thickness as shares.
const SIDES: Array[Vector3] = [Vector3(20.0, 0.86, 0.70), Vector3(-19.0, 0.78, 0.64), Vector3(4.0, 0.66, 0.60)]

## Metres across at its broadest.
const THICK: float = 0.95

var _wedge: MeshInstance3D
var _heart: MeshInstance3D
var _sides: Array[MeshInstance3D] = []
var _halo: MeshInstance3D
var _blow: int = 0
var _root: Vector3 = Vector3.INF


func _build() -> void:
	drawings = FxFlecks.LASTS
	_blow = int(data.params.get("blow", 0))
	_wedge = FireFx.body(_blow * 7 + 1, 11.0, 0.50, 1.5)
	add_child(_wedge)
	for i: int in SIDES.size():
		var s: MeshInstance3D = FireFx.body(_blow * 7 + 3 + i, 12.0, 0.75, 1.9)
		add_child(s)
		_sides.append(s)
	_heart = FireFx.body(_blow * 7 + 6, 14.0, 0.4, 1.3)
	add_child(_heart)
	_halo = FireFx.halo(3.4, 0.40)
	add_child(_halo)
	var flecks: FxFlecks = FxFlecks.make(Vector3(0, 0.10, -1), 8, 1.0, _blow * 11 + 5, 5.0, 46.0)
	flecks.position = Vector3(0, Fighter.CHEST + 0.1, -data.reach * 0.62)
	add_child(flecks)


func _show(age: float) -> void:
	if age >= WEAR.size():
		# Only the sparks are left.
		for mi: MeshInstance3D in _sides + [_wedge, _heart, _halo]:
			mi.visible = false
		return
	# It starts where the fist or the foot is on the blow, and stays there
	# when they draw back.
	if _root == Vector3.INF or age <= 1.0:
		var bone: StringName = [&"hand_l", &"hand_r", &"foot_r"][_blow]
		_root = from_hand(bone, Vector3(-0.1 if _blow == 0 else 0.1, Fighter.CHEST + (0.1 if _blow == 2 else 0.0), -0.75))
	var tip := Vector3(_root.x * 0.4, Fighter.CHEST + 0.05, -data.reach)
	var way: Vector3 = tip - _root
	var from: Vector3 = _root + way * Stepped.along(LET_GO, age)
	var to: Vector3 = _root + way * Stepped.along(OUT, age)
	var worn: float = Stepped.along(WEAR, age)
	# Flame climbs: the tip is over their shoulder by the time it lets go.
	var rise: float = 0.28 + 0.22 * age
	FireFx.throw(_wedge, from, to, THICK, rise, Vector3.ZERO, 0.38, 0.72)
	FireFx.wear(_wedge, worn)
	for i: int in SIDES.size():
		var side: Vector3 = SIDES[i]
		var off: Vector3 = way.rotated(Vector3.UP, deg_to_rad(side.x * (1.0 + 0.35 * age)))
		FireFx.throw(_sides[i], from.lerp(to, 0.12), _root + off * Stepped.along(OUT, age) * side.y, THICK * side.z, rise * [1.2, 1.5, 2.2][i],
			Vector3.ZERO, 0.45, 0.8, 0.45)
		FireFx.wear(_sides[i], worn + 0.10)
	# The heart is hottest at the hand and the first to go.
	_heart.visible = age < 2.0
	if _heart.visible:
		FireFx.throw(_heart, from, from.lerp(to, 0.66), THICK * 0.55, rise * 0.5, Vector3.ZERO, 0.5, 0.8, 1.6)
		FireFx.wear(_heart, worn * 1.3)
	_halo.position = from.lerp(to, 0.4)
	_halo.visible = age < 3.0
	(_halo.material_override as ShaderMaterial).set_shader_parameter(&"strength", 0.40 * (1.0 - age / 3.0))
