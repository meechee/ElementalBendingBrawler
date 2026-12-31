extends Node3D
## Mason's Three: a cobble sent off a short bridge hand. It tumbles with a few
## thin lines of speed coming off its edges.
##
## Two things here are the picture and not the rule, so that the player can
## see the throw from a camera behind and above the thrower. The cobble is
## drawn larger than the move's hit radius. And it leaves from the side of
## the body it was struck on, outside the shoulder, and closes on the line
## the shot really flies; drawn on the true line it would spend most of its
## short flight hidden behind the thrower's own back.

## Radius of the drawn cobble, in metres.
const SIZE: float = FxCobbleTrail.COBBLE

var _def: ElementDef
var _reach: float = 2.5
var _from := Vector3.INF
var _flights: Array[Node3D] = []
var _sides: Array[float] = []
var _stones: Array[Node3D] = []
var _lines: Array[Node3D] = []
var _trails: Array[FxCobbleTrail] = []
## Which way it went when it was thrown. Caught on a guard it goes another,
## and then along the true line: there is no fist it has to leave from.
var _yaw: float = 0.0
var _turned: bool = false
## The way the shot has come.
var _way := Traced.new()
var _born: int = 0


func setup(def: ElementDef, data: MoveData) -> void:
	_def = def
	_reach = maxf(data.reach, 0.5)


func _ready() -> void:
	_born = Stepped.tick()
	# The string goes lead hand, rear hand, both: left, right, one each side.
	match _string():
		1:
			_add_flight(1.0, SIZE)
		2:
			_add_flight(-1.0, SIZE * FxCobbleTrail.PAIR)
			_add_flight(1.0, SIZE * FxCobbleTrail.PAIR)
		_:
			_add_flight(-1.0, SIZE)
	_place(0.0)


func _add_flight(side: float, size: float) -> void:
	var flight := Node3D.new()
	add_child(flight)
	_flights.append(flight)
	_sides.append(side)
	# The stone the heel has just knocked out of the floor on this side.
	var shot: Projectile = get_parent() as Projectile
	var popped: FxCobblePop = FxCobblePop.last_of(MoveFx.root_near(self), shot.owner_slot, side) if shot != null else null
	var stone: Node3D = FxCobblePop.cobble(size, popped.seed_value if popped != null else randi())
	if popped != null:
		popped.strike()
	flight.add_child(stone)
	_stones.append(stone)
	var lines: Array[Dictionary] = []
	var own: int = _flights.size() * 17
	for i: int in 6:
		var a: float = TAU * (i + 0.6 * DrawnFx.rnd(own, i)) / 6.0
		var off: Vector3 = Vector3(cos(a), sin(a), 0.0) * size * (0.70 + 0.32 * DrawnFx.rnd(own, i + 10))
		var near: float = size * (0.1 + 1.2 * DrawnFx.rnd(own, i + 20))
		var long: float = size * (3.0 + 3.4 * DrawnFx.rnd(own, i + 30))
		lines.append({"points": PackedVector3Array([off + Vector3(0, 0, near), off * 0.95 + Vector3(0, 0, near + long * 0.4), off * 0.85 + Vector3(0, 0, near + long)]),
			"width": size * (0.10 + 0.16 * DrawnFx.rnd(own, i + 40)), "shape": Paint.LEAF})
	var speed: MeshInstance3D = Paint.node(Paint.many(lines), Paint.stroke(EarthFx.DUST_TONES, own, Paint.CLEAN))
	flight.add_child(speed)
	_lines.append(speed)


## Which strike of the string the thrower is on.
func _string() -> int:
	var shot: Projectile = get_parent() as Projectile
	if shot == null:
		return 0
	var world: SimWorld = shot.get_parent() as SimWorld
	if world == null or shot.owner_slot < 0 or shot.owner_slot >= world.fighters.size():
		return 0
	return world.fighters[shot.owner_slot].string_step


func _place(u: float) -> void:
	for i: int in _flights.size():
		_flights[i].position = Vector3.ZERO if _turned else FxCobbleTrail.offset(u, _sides[i])


func _process(_delta: float) -> void:
	var shot: Node3D = get_parent() as Node3D
	if shot == null or shot.is_queued_for_deletion():
		return
	if _from == Vector3.INF:
		_begin(shot)
	elif absf(angle_difference(shot.global_rotation.y, _yaw)) > 0.3:
		_stop()
		_turned = true
		_begin(shot)
	_way.put(shot.global_position)
	var come: float = _come(shot)
	_place(come / _reach)
	for trail: FxCobbleTrail in _trails:
		trail.come = come
	var n: float = Stepped.age(_born) * Sim.POSE_TICKS / Stepped.FX_TICKS
	for i: int in _stones.size():
		_stones[i].rotation = FxCobblePop.turned(FxCobblePop.RISES) + Vector3(n * 0.66, n * 0.3, 0)
	var d: float = Stepped.picture()
	for i: int in _lines.size():
		# Never longer than the way it has come: the thrower stands behind it.
		_lines[i].visible = come > 0.4
		_lines[i].scale.z = minf(come / (SIZE * 6.0), 1.0) * (0.86 + 0.14 * sin(d * 1.7 + i * PI))
		_lines[i].rotation.z = d * 0.45 + i * 2.1


func _exit_tree() -> void:
	_stop()


## It leaves its dust in the air, not on itself, so that the dust stays when
## the stone has broken on somebody.
func _begin(shot: Node3D) -> void:
	_from = shot.global_position
	_way = Traced.new()
	_yaw = shot.global_rotation.y
	var root: Node3D = MoveFx.root_near(self)
	if root == null or _turned:
		return
	for i: int in _flights.size():
		var trail: FxCobbleTrail = FxCobbleTrail.make(randi() % 9973, _sides[i], _reach)
		trail.position = _from
		trail.rotation.y = _yaw
		root.add_child(trail)
		_trails.append(trail)


func _stop() -> void:
	var shot: Node3D = get_parent() as Node3D
	for trail: FxCobbleTrail in _trails:
		if is_instance_valid(trail):
			trail.stop(_come(shot) if shot != null and not _turned else trail.come)
	_trails.clear()


func _come(shot: Node3D) -> float:
	var here: Vector3 = _way.seen() if not _way.is_empty() else shot.global_position
	return Vector2(here.x - _from.x, here.z - _from.z).length()
