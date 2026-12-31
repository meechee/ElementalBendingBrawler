class_name FxHandTrail
extends Node3D
## The element gathering on a fighter's hands as they wind up and following
## them round: a ribbon along the way each hand has really gone, thicker the
## faster it moves. It lasts as long as the move's wind-up and blow, then
## dries out where it is.

## Ticks of the hand's path that are drawn.
const LONG: int = 13
## A hand this fast, metres a second, draws the ribbon at its full width.
const FULL_AT: float = 5.0
const DRY: float = 2.0
const BONES: Array[StringName] = [&"hand_r", &"hand_l"]

var fighter: Fighter
var rig: FighterRig
var bones: Array[StringName] = BONES
## Metres across at its broadest.
var width: float = 0.17
var _long: int = LONG
var _trade: StringName
var _began: int = 0
var _paths: Array[PackedVector3Array] = []
var _drawn: Array[MeshInstance3D] = []
var _last_tick: int = -1
var _picture: int = -1
var _over: int = -1


## A trail for the move `who` has just begun, or null if their body has no
## hands to follow or their trade leaves none.
static func behind(who: Fighter) -> FxHandTrail:
	var body: FighterRig = MoveFx.rig_of(who)
	if body == null or who.element == null or who.element.id == &"earth":
		return null
	if who.element.id == &"air" and who.current_slot != Sim.SLOT_LIGHT:
		# The wind is wound round the whole of them then.
		return null
	if who.element.id == &"water" and who.current_slot in [Sim.SLOT_HEAVY, Sim.SLOT_RANGED]:
		# So is the water.
		return null
	var out := FxHandTrail.new()
	out.fighter = who
	out.rig = body
	out._trade = who.element.id
	out._began = who.world.tick
	if out._trade == &"fire":
		# Flame does not trail like a ribbon: it is short and comes to a point.
		out._long = 9
		out.width = 0.22
	elif out._trade == &"air":
		# Long: it shows the whole of the turn that made it.
		out._long = 18
		out.width = 0.20
	return out


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	for i: int in bones.size():
		var mi: MeshInstance3D = Paint.node(null, _paint(i))
		add_child(mi)
		_drawn.append(mi)
		_paths.append(PackedVector3Array())


func _paint(i: int) -> ShaderMaterial:
	if _trade == &"fire":
		return FireFx.paint(i * 7 + _began, 6.0, 0.85, 1.7)
	if _trade == &"air":
		return WindFx.paint(i * 7 + _began, 5.0, 0.4)
	return WaterFx.paint(i * 7 + _began, 3.0, 0.14)


func _process(_delta: float) -> void:
	if fighter == null or not is_instance_valid(fighter) or not is_instance_valid(rig):
		queue_free()
		return
	if _over < 0:
		_follow()
		return
	var age: float = Stepped.age(_over)
	if age >= DRY or age < 0.0:
		queue_free()
		return
	for mi: MeshInstance3D in _drawn:
		(mi.material_override as ShaderMaterial).set_shader_parameter(&"wear", 0.25 + 0.75 * age / DRY)


func _follow() -> void:
	var now: int = Stepped.tick()
	if now == _last_tick:
		return
	_last_tick = now
	if fighter.status != Fighter.Status.MOVE or fighter.current_slot == Sim.SLOT_MOBILITY or fighter.current.phase() == 2:
		_over = now
		return
	for i: int in bones.size():
		_paths[i].append(rig.point(bones[i]))
		if _paths[i].size() > _long:
			_paths[i].remove_at(0)
	if Stepped.picture() == _picture:
		return
	_picture = Stepped.picture()
	for i: int in bones.size():
		_ribbon(_drawn[i], _paths[i])


func _ribbon(mi: MeshInstance3D, path: PackedVector3Array) -> void:
	var n: int = path.size()
	mi.visible = n >= 4 and path[0].distance_to(path[n - 1]) >= 0.25
	if not mi.visible:
		return
	# Hands jerk; what trails off them does not.
	path = path.duplicate()
	for pass_number: int in 2:
		var before: Vector3 = path[0]
		for k: int in range(1, n - 1):
			var here: Vector3 = path[k]
			path[k] = here * 0.5 + (before + path[k + 1]) * 0.25
			before = here
	var points := PackedVector3Array()
	var radii := PackedFloat32Array()
	var foam := PackedFloat32Array()
	for i: int in n:
		var k: int = n - 1 - i
		var u: float = float(i) / (n - 1)
		var speed: float = path[k].distance_to(path[maxi(k - 1, 0)]) / Sim.DT if k > 0 else 0.0
		points.append(path[k])
		radii.append(width * 0.5 * clampf(speed / FULL_AT, 0.25, 1.0) * sqrt(maxf(1.0 - u, 0.0)) * (0.55 + 0.45 * minf(u * 5.0, 1.0)))
		# Wind thins out behind the hand; the others are fullest at it.
		foam.append(0.8 * u * u if _trade == &"air" else (0.9 if _trade == &"fire" else 0.35) * (1.0 - u))
	if _trade == &"fire":
		# A flame's tip is what the hand left behind.
		points.reverse()
		radii.reverse()
		foam.reverse()
	Bodies.along(mi, points, radii, foam)
