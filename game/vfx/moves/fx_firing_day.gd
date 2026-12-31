class_name FxFiringDay
extends Node3D
## Firing Day: the kick lets a wall of flame go. It rolls out over the floor
## as one mass, hot at the front, as far as the rules have it burn; tall licks
## stand up out of it where it has passed, and it comes apart from behind.
## Drawn from the move, so that its front is where the front of the flame is.

const DIES: float = 9.0
## Licks a tick while it rolls, and while it burns down.
const ROLLS: int = 7
const BURNS: int = 3

var fighter: Fighter
var move: MoveBehaviour
var _from := Vector3.ZERO
var _way := Vector3.FORWARD
var _fire: FlameField
var _over: int = -1
var _last: int = -1
var _far: float = 0.0
var _scorch: MeshInstance3D


static func over(who: Fighter) -> FxFiringDay:
	var out := FxFiringDay.new()
	out.fighter = who
	out.move = who.current
	out._from = who.pos * Vector3(1, 0, 1)
	out._way = Vector3(who.facing.x, 0, who.facing.y)
	return out


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_fire = FlameField.new()
	_fire.owner_fighter = fighter
	add_child(_fire)
	var lines: Array[Dictionary] = []
	for i: int in 9:
		var a: float = deg_to_rad(lerpf(-26.0, 26.0, i / 8.0) + 4.0 * (DrawnFx.rnd(i, 3) - 0.5))
		var way := Vector3(sin(a), 0, -cos(a))
		var from: float = 1.0 + 1.6 * DrawnFx.rnd(i, 5)
		lines.append({"points": PackedVector3Array([way * from, way * (from + 3.0), way * (7.0 + 2.6 * DrawnFx.rnd(i, 8))]),
			"width": 0.55 + 0.5 * DrawnFx.rnd(i, 2), "shape": Vector3(0.1, 1.0, 0.2)})
	_scorch = Paint.node(Paint.many(lines), Paint.stroke(FireFx.SCORCH, 8, {&"lie_flat": 1.0, &"ragged": 0.6, &"dry_from": 0.5, &"bristles": 7.0}))
	_scorch.transform = Transform3D(Basis.looking_at(_way), _from + Vector3(0, 0.032, 0))
	_scorch.visible = false
	add_child(_scorch)
	FireFx.sparks(_fire, _from + _way * 1.8 + Vector3(0, 1.2, 0), _way * 11.0 + Vector3(0, 2.0, 0), 12, 9)


func _process(_delta: float) -> void:
	if Stepped.tick() == _last:
		return
	_last = Stepped.tick()
	var going: bool = is_instance_valid(fighter) and fighter.status == Fighter.Status.MOVE and fighter.current == move
	if going:
		_far = maxf(_far, move.call(&"front"))
	if _over < 0 and (not going or move.t > move.settles_at() - 10):
		_over = _last
	var gone: float = 0.0
	if _over >= 0:
		gone = Stepped.age(_over) / DIES
		if gone >= 1.0 or gone < 0.0:
			queue_free()
			return
	var share: float = maxf(_far, 0.6) / float(move.data.reach)
	if gone == 0.0:
		_pour(share)
	_scorch.visible = share > 0.3
	(_scorch.material_override as ShaderMaterial).set_shader_parameter(&"wear", clampf(1.0 - share + gone * 0.6, 0.0, 1.0))


func _pour(share: float) -> void:
	var rolling: bool = share < 0.999
	for i: int in ROLLS if rolling else BURNS:
		var n: int = _last * 11 + i
		# Three broad ones shoulder to shoulder at the front, the rest behind.
		var front: bool = rolling and i < 3
		var a: float = deg_to_rad((i - 1) * 17.0 if front else lerpf(-25.0, 25.0, DrawnFx.rnd(n, 1)))
		var way: Vector3 = _way.rotated(Vector3.UP, a + 0.12 * (DrawnFx.rnd(n, 2) - 0.5))
		var along: float = _far * (0.86 if front else lerpf(0.25, 0.95, sqrt(DrawnFx.rnd(n, 3))))
		var wide: float = 0.35 + 0.65 * along / float(move.data.reach)
		var at: Vector3 = _from + way * maxf(along, 0.7) + Vector3(0, lerpf(1.15, 0.65, share) + 0.4 * (DrawnFx.rnd(n, 4) - 0.5), 0)
		if front:
			_fire.lick(at, way * 9.0 + Vector3(0, 0.8, 0), 1.75 * wide, 0.42, 1.2, 0.9, 4.0, 4.0)
		else:
			_fire.lick(at, way * 3.5 + Vector3(0, lerpf(1.5, 4.5, DrawnFx.rnd(n, 5)), 0), lerpf(0.8, 1.3, DrawnFx.rnd(n, 6)) * wide,
				lerpf(0.35, 0.65, DrawnFx.rnd(n, 7)), 0.85, 1.15, 3.0, 5.0)
