class_name FxFlue
extends Node3D
## Flue Jump: a jet of flame from each heel that streams out along the way
## they really went, and the line it scorches on the floor below. The jets
## burn out in the air behind once the jump is over; the line stays longer.

const HEELS: Array[StringName] = [&"foot_l", &"foot_r"]
## Ticks of the heels' way that are kept, and drawings the line stays.
const LONG: int = 11
const STAYS: float = 14.0

var fighter: Fighter
var rig: FighterRig
var _paths: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array()]
var _floor_from: Vector3 = Vector3.INF
var _scorch: MeshInstance3D
var _last_tick: int = -1
var _over: int = -1


static func behind(who: Fighter) -> FxFlue:
	var f := FxFlue.new()
	f.fighter = who
	f.rig = MoveFx.rig_of(who)
	return f


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_scorch = Paint.node(scorch_mesh(), Paint.stroke(FireFx.SCORCH, 6, {&"lie_flat": 1.0, &"ragged": 0.7, &"dry_from": 0.5, &"bristles": 6.0}))
	_scorch.visible = false
	add_child(_scorch)


## One line a metre long, laid once and stretched.
static func scorch_mesh() -> ArrayMesh:
	if _line == null:
		_line = Paint.many([
			{"points": PackedVector3Array([Vector3(0.10, 0, 0), Vector3(0.13, 0, 0.5), Vector3(0.09, 0, 1.0)]), "width": 0.26, "shape": Vector3(0.3, 1.0, 0.4)},
			{"points": PackedVector3Array([Vector3(-0.12, 0, 0.06), Vector3(-0.10, 0, 0.5), Vector3(-0.14, 0, 0.9)]), "width": 0.20, "shape": Vector3(0.3, 1.0, 0.4)},
		] as Array[Dictionary])
	return _line

static var _line: ArrayMesh


func _process(_delta: float) -> void:
	if _over < 0:
		_follow()
	if _over < 0:
		return
	var age: float = Stepped.age(_over)
	if age >= STAYS or age < 0.0:
		queue_free()
		return
	(_scorch.material_override as ShaderMaterial).set_shader_parameter(&"wear", clampf(age / STAYS, 0.0, 1.0))


func _follow() -> void:
	if fighter == null or not is_instance_valid(fighter):
		queue_free()
		return
	var now: int = Stepped.tick()
	if now == _last_tick:
		return
	_last_tick = now
	if fighter.current_slot != Sim.SLOT_MOBILITY or fighter.status != Fighter.Status.MOVE or fighter.current.phase() == 2:
		_over = now
		return
	for i: int in HEELS.size():
		var at: Vector3 = rig.point(HEELS[i]) if rig != null and is_instance_valid(rig) else fighter.pos + Vector3(0.14 * (i * 2 - 1), 0.5, 0)
		_paths[i].append(at)
		if _paths[i].size() > LONG:
			_paths[i].remove_at(0)
	if fighter.current.phase() == 1 and _floor_from == Vector3.INF:
		_floor_from = fighter.pos * Vector3(1, 0, 1)
	# It goes too fast to be drawn at the effects' own pace: a jet that lagged
	# three ticks would come from a metre and a half behind the heel.
	for i: int in HEELS.size():
		_stream(_paths[i], i)
	if _floor_from != Vector3.INF:
		var went: Vector3 = _floor_from - fighter.pos * Vector3(1, 0, 1)
		_scorch.visible = went.length() > 0.5
		if _scorch.visible:
			# Its head is where they are; it runs back from there.
			_scorch.transform = Transform3D(Basis.looking_at(-went.normalized()) * Basis.from_scale(Vector3(1.0, 1.0, went.length())),
				fighter.pos * Vector3(1, 0, 1) + Vector3(0, 0.03, 0))


## Each heel lets licks go all along the way it has come since the last tick,
## pushed out behind it.
func _stream(path: PackedVector3Array, which: int) -> void:
	var n: int = path.size()
	if n < 2 or path[n - 1].distance_to(path[n - 2]) < 0.02:
		return
	var fire: FlameField = FlameField.of(fighter)
	var went: Vector3 = path[n - 1] - path[n - 2]
	for k: int in 2:
		var m: int = _last_tick * 2 + k + which * 50
		var off := Vector3(DrawnFx.rnd(m, 1) - 0.5, DrawnFx.rnd(m, 2) - 0.4, DrawnFx.rnd(m, 3) - 0.5)
		fire.lick(path[n - 1] - went * 0.5 * k + off * 0.08, -went.normalized() * 2.5 + off * 2.0, lerpf(0.26, 0.42, DrawnFx.rnd(m, 4)),
			lerpf(0.22, 0.42, DrawnFx.rnd(m, 5)), 0.95, 1.0, 4.0, 5.0)
