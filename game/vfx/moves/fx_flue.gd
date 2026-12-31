class_name FxFlue
extends Node3D
## Flue Jump: a jet of flame from each heel that streams out along the way
## they really went, and the line it scorches on the floor below. The jets
## burn out in the air behind once the jump is over; the line stays longer.

const HEELS: Array[StringName] = [&"foot_l", &"foot_r"]
## Ticks of travel a jet is long, and drawings the two take to go.
const LONG: int = 11
const DRY: float = 2.4
const STAYS: float = 14.0

var fighter: Fighter
var rig: FighterRig
var _paths: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array()]
var _floor_from: Vector3 = Vector3.INF
var _jets: Array[MeshInstance3D] = []
var _scorch: MeshInstance3D
var _last_tick: int = -1
var _picture: int = -1
var _over: int = -1


static func behind(who: Fighter) -> FxFlue:
	var f := FxFlue.new()
	f.fighter = who
	f.rig = MoveFx.rig_of(who)
	return f


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	for i: int in HEELS.size():
		var jet: MeshInstance3D = FireFx.body(i * 11 + 4, 7.0, 0.85, 1.0)
		add_child(jet)
		_jets.append(jet)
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
	for jet: MeshInstance3D in _jets:
		jet.visible = jet.visible and age < DRY
		FireFx.wear(jet, 0.15 + 0.85 * age / DRY)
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
	_picture = Stepped.picture()
	for i: int in HEELS.size():
		_stream(_jets[i], _paths[i])
	if _floor_from != Vector3.INF:
		var went: Vector3 = _floor_from - fighter.pos * Vector3(1, 0, 1)
		_scorch.visible = went.length() > 0.5
		if _scorch.visible:
			# Its head is where they are; it runs back from there.
			_scorch.transform = Transform3D(Basis.looking_at(-went.normalized()) * Basis.from_scale(Vector3(1.0, 1.0, went.length())),
				fighter.pos * Vector3(1, 0, 1) + Vector3(0, 0.03, 0))


func _stream(mi: MeshInstance3D, path: PackedVector3Array) -> void:
	var n: int = path.size()
	mi.visible = n >= 3 and path[0].distance_to(path[n - 1]) > 0.3
	if not mi.visible:
		return
	var points := PackedVector3Array()
	for i: int in n:
		var u: float = float(i) / (n - 1)
		# The tip is what they left behind, and it has had time to climb.
		points.append(path[i] + Vector3(0.05 * sin(i * 1.3 + _picture), 0.24 * (1.0 - u) * (1.0 - u), 0))
	Bodies.along(mi, points, FireFx.tongue(n, 0.36, 0.62, 0.45), FireFx.heat(n, 0.55))
