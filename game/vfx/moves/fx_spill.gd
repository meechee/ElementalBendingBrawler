class_name FxSpill
extends DrawnFx
## Water that was let go of, coming down on the floor: a low crown leaps up
## round the spot and curls over, a few drops fly off it, and rings run out
## along the ground. Finer than FxSplash, which is a blow: this one is looked
## at from close by.

const LASTS: int = 7
const DROPS: int = 9
const FALLS: float = 9.0

var size: float = 1.0
var seed_value: int = 0
var _crown: MeshInstance3D
var _rings: MeshInstance3D
var _drops: Array[MeshInstance3D] = []
var _throws: Array[Vector3] = []


static func make(big: float, seed_number: int) -> FxSpill:
	var s := FxSpill.new()
	s.size = big
	s.seed_value = seed_number
	return s


func _build() -> void:
	drawings = LASTS
	_crown = Paint.node(Paint.crown(seed_value, 12, 0.18 * size, 0.70 * size, 0.60 * size, 0.15 * size), Paint.stroke(WaterFx.SPRAY, seed_value, Paint.CLEAN))
	add_child(_crown)
	_rings = Paint.node(Paint.many([
		{"points": Paint.arc(0.55, 360.0 * rnd(seed_value, 1), 290.0, 24), "width": 0.06, "shape": Vector3(0.1, 1.0, 0.2)},
		{"points": Paint.arc(0.85, 360.0 * rnd(seed_value, 2), 230.0, 24), "width": 0.045, "shape": Vector3(0.1, 1.0, 0.2)},
		{"points": Paint.arc(1.15, 360.0 * rnd(seed_value, 3), 170.0, 24), "width": 0.03, "shape": Vector3(0.1, 1.0, 0.2)},
	] as Array[Dictionary]), Paint.stroke(WaterFx.FILM, seed_value + 2, {&"lie_flat": 1.0, &"ragged": 0.15, &"dry_from": 0.9}))
	_rings.position.y = 0.03
	add_child(_rings)
	for i: int in DROPS:
		var turn: float = TAU * (i + 0.7 * rnd(seed_value, i + 10)) / DROPS
		var out: float = lerpf(0.7, 1.7, rnd(seed_value, i + 30)) * size
		_throws.append(Vector3(cos(turn) * out, lerpf(1.6, 2.9, rnd(seed_value, i + 50)) * sqrt(size), sin(turn) * out))
		var long: float = lerpf(0.05, 0.10, rnd(seed_value, i + 70)) * sqrt(size)
		var drop: MeshInstance3D = Paint.node(Paint.through(PackedVector3Array([Vector3.ZERO, Vector3(0, -long * 0.5, 0), Vector3(0, -long, 0)]), long * 0.42, Vector3(0.35, 1.0, 0.0)),
			Paint.stroke(WaterFx.SPRAY, seed_value + i, Paint.CLEAN))
		add_child(drop)
		_drops.append(drop)


func _draw_age(age: float) -> void:
	_crown.visible = age < 4.0
	if _crown.visible:
		_crown.scale = Vector3(1, 0, 1) * Stepped.along([0.62, 1.0, 1.20, 1.30, 1.36], age) + Vector3.UP * Stepped.along([0.55, 1.05, 1.0, 0.70, 0.3], age)
		(_crown.material_override as ShaderMaterial).set_shader_parameter(&"full", Stepped.along([1.0, 0.95, 0.62, 0.26, 0.04], age))
	_rings.scale = Vector3.ONE * size * Stepped.along([0.35, 0.75, 1.0, 1.16, 1.28, 1.36, 1.42, 1.46], age)
	(_rings.material_override as ShaderMaterial).set_shader_parameter(&"wear", clampf(age / LASTS, 0.0, 1.0))
	var t: float = age * Sim.POSE_TICKS * Sim.DT
	for i: int in _drops.size():
		var at: Vector3 = _throws[i] * t - Vector3(0, 0.5 * FALLS * t * t, 0)
		_drops[i].visible = at.y > 0.0 and age > 0.0
		if not _drops[i].visible:
			continue
		var goes: Vector3 = _throws[i] - Vector3(0, FALLS * t, 0)
		_drops[i].position = at + Vector3(0, 0.05, 0)
		_drops[i].basis = Basis(Quaternion(Vector3.UP, goes.normalized()))
