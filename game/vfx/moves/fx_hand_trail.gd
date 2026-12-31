class_name FxHandTrail
extends Node3D
## The element gathering on a fighter's hands as they wind up and following
## them round: a ribbon along the way each hand has really gone, thicker the
## faster it moves. It lasts as long as the move's wind-up and blow, then its
## end catches up with the hand while it dries, so none of it is left hanging
## where a hand used to be.

## Ticks of the hand's path that are drawn.
const LONG: int = 13
## A hand this fast, metres a second, draws the ribbon at its full width.
const FULL_AT: float = 5.0
const DRY: float = 2.0
const BONES: Array[StringName] = [&"hand_r", &"hand_l"]
## A flame on a limb that is not the one striking: how big it is, and how
## many ticks of its path it streams along.
const PILOT: float = 0.42
const PILOT_LONG: int = 4
## A fist nearer the chest than the first burns small, so that it does not
## hide their face; past the second, metres, it is as big as it gets.
const TUCKED: Vector2 = Vector2(0.32, 0.62)
## A foot lights as it leaves the floor, metres.
const LIFTED: Vector2 = Vector2(0.16, 0.42)

var fighter: Fighter
var rig: FighterRig
var bones: Array[StringName] = BONES
## Metres across at its broadest.
var width: float = 0.17
var full_at: float = FULL_AT
## How thick a ribbon is right at the hand, as a share of what it is behind it.
var blunt: float = 0.55
var _long: int = LONG
var _trade: StringName
var _began: int = 0
var _born: int = 0
var _move: MoveBehaviour
var _paths: Array[Traced] = []
var _drawn: Array[MeshInstance3D] = []
var _over: int = -1
## Where each limb was a tick ago, and the tick its fire was last fed.
var _was := PackedVector3Array()
var _burnt: int = -1
## How many ticks of the way are drawn now.
var _shows: float = 0.0
## The tick of the move, for a flame that burns down with it.
var _shown := Shown.new()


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
	out._move = who.current
	if out._trade == &"fire":
		# Both fists burn, and the flame streams off them and climbs.
		out._long = 9
		out.width = 0.33
		out.bones = burning(who)
	elif out._trade == &"air":
		# Long: it shows the whole of the turn that made it.
		out._long = 18
		out.width = 0.20
	return out


## The limbs an Emberwright's move sets alight: the fists, and any foot it
## kicks with.
static func burning(who: Fighter) -> Array[StringName]:
	var out: Array[StringName] = BONES.duplicate()
	match who.current_slot:
		Sim.SLOT_HEAVY:
			out.append(&"foot_r")
		Sim.SLOT_LIGHT:
			if who.string_step == 2:
				out.append(&"foot_r")
		Sim.SLOT_SIGNATURE:
			out.append_array([&"foot_l", &"foot_r"] as Array[StringName])
	return out


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_born = Stepped.tick()
	for i: int in bones.size():
		_paths.append(Traced.new())
		_was.append(Vector3.INF)
		if _trade == &"fire":
			# All of a fighter's fire is one drawing: see FlameField.
			continue
		var mi: MeshInstance3D = Paint.node(null, _paint(i))
		add_child(mi)
		_drawn.append(mi)


func _paint(i: int) -> ShaderMaterial:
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
	_draw_on(_long * (1.0 - age / DRY))
	for mi: MeshInstance3D in _drawn:
		(mi.material_override as ShaderMaterial).set_shader_parameter(&"wear", 0.25 + 0.75 * age / DRY)


func _follow() -> void:
	if _is_over():
		_over = Stepped.tick()
	_draw_on(_long)


## Where the hands are now, and the last `long` ticks of the way they came.
func _draw_on(long: float) -> void:
	_shows = long
	for i: int in bones.size():
		_paths[i].mark(rig.point(bones[i]))
		_paths[i].keep(_long)
		if _trade != &"fire":
			_ribbon(_drawn[i], i, long)
	if _trade == &"fire" and Stepped.tick() != _burnt:
		_burnt = Stepped.tick()
		if _over < 0:
			for i: int in bones.size():
				_burn(i)


## The move it belongs to is done with it, or was broken off.
func _is_over() -> bool:
	return fighter.status != Fighter.Status.MOVE or fighter.current_slot == Sim.SLOT_MOBILITY or fighter.current != _move \
			or (fighter.current.phase() == 2 and _trade != &"fire")


## How big the flame on a limb is, 0 to 1. The one that strikes burns in
## full. When that is a foot, the fists only keep a pilot light.
func burns(which: int) -> float:
	var at: Vector3 = _paths[which].seen()
	if bones[which] in [&"foot_l", &"foot_r"]:
		return smoothstep(LIFTED.x, LIFTED.y, at.y - fighter.pos.y)
	var out: float = lerpf(PILOT, 1.0, smoothstep(TUCKED.x, TUCKED.y, at.distance_to(rig.point(&"chest"))))
	return minf(out, PILOT) if bones.size() > BONES.size() else out


## A flame held on a limb: every tick it lets one lick go, which keeps some of
## the limb's own speed and climbs. Standing still it stands on the fist;
## swung, it streams out behind it.
func _burn(which: int) -> void:
	var at: Vector3 = rig.point(bones[which])
	var goes: Vector3 = (at - _was[which]) * Sim.TICK_RATE if _was.size() > which and _was[which] != Vector3.INF else Vector3.ZERO
	_was[which] = at
	var big: float = burns(which)
	if big < 0.05:
		return
	var grown: float = clampf(0.6 + 0.4 * Stepped.age(_born), 0.0, 1.0) * big
	if _move != null and _move.phase() == 2:
		# It burns down as they draw back.
		grown *= lerpf(1.0, 0.45, clampf(inverse_lerp(_move.settles_at() - 14.0, _move.settles_at(), _move.t), 0.0, 1.0))
	var fast: float = goes.length()
	var fire: FlameField = FlameField.of(fighter)
	var now: int = Stepped.tick()
	# One for each hand's breadth it has gone, so a fast fist leaves no beads.
	var many: int = clampi(ceili(fast * Sim.DT / 0.16), 1, 3) if (now + which) % 2 == 0 or fast > 4.0 else 0
	for k: int in many:
		var back: float = float(k) / many
		var off := Vector3(DrawnFx.rnd(now, which * 7 + k) - 0.5, 0.3, DrawnFx.rnd(now, which * 7 + k + 40) - 0.5)
		fire.lick(at - goes * Sim.DT * back + off * 0.10 * grown, goes * 0.16 + off * 1.1, width * 0.95 * grown,
			lerpf(0.15, 0.25, big), 0.85, 1.0, 5.0, 4.0)


## A hand that hardly moves leaves nothing behind it: how far this one has.
func _goes(path: PackedVector3Array) -> float:
	return path[0].distance_to(path[-1])


func _ribbon(mi: MeshInstance3D, which: int, long: float) -> void:
	var ticks: float = minf(maxf(long - 1.0, 0.5), _paths[which].lasted())
	var path: PackedVector3Array = _paths[which].points(ticks, _long)
	var grown: float = smoothstep(0.10, 0.40, _goes(path))
	mi.visible = ticks > 0.5 and grown > 0.0
	if not mi.visible:
		return
	var n: int = path.size()
	var each: float = ticks / (n - 1) * Sim.DT
	# Hands jerk; what trails off them does not.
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
		var speed: float = path[k].distance_to(path[maxi(k - 1, 0)]) / each if k > 0 else 0.0
		points.append(path[k])
		radii.append(grown * width * 0.5 * clampf(speed / full_at, 0.25, 1.0) * sqrt(maxf(1.0 - u, 0.0)) * lerpf(blunt, 1.0, minf(u * 5.0, 1.0)))
		# Wind thins out behind the hand; water is fullest at it.
		foam.append(0.8 * u * u if _trade == &"air" else 0.35 * (1.0 - u))
	Bodies.along(mi, points, radii, foam)
