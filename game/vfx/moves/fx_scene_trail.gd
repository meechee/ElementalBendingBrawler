class_name FxSceneTrail
extends FxHandTrail
## The element on a fighter's limbs in an entrance or a win: a flame held on
## a fist or streaming off a leg, wind drawn along behind the hands, a cord of
## water led by each palm. It looks as it does in a fight, but no move is
## behind it. It lasts as many ticks as the scene says and goes when the scene
## does.

## Ticks it takes to catch and to die down.
const CATCHES: float = 7.0
const DIES: float = 9.0
## Water hangs from the palm like a cord that weighs little: so many links,
## each this long in metres once it has been drawn out, which takes so many
## ticks. It is pulled down this hard (metres a second, each second), slowed
## by this share of its speed every tick, and as stiff as this, 0 to 1.
const LINKS: int = 24
const LINK: float = 0.040
const DRAWN_OUT: float = 26.0
const WEIGHT: float = 5.0
const DRAGS: float = 0.05
const STIFF: float = 0.24
## Ticks before the end at which the hand lets go of it unless the scene says
## `drop`, and how hard it falls then.
const LETS_GO: int = 24
const FALLS: float = 9.0
## How thick the cord is, metres to either side, and the strand wound round it.
const CORD: float = 0.030
const STRAND: float = 0.011

var _ends: int = 0
var _drop: int = LETS_GO
var _big: float = 1.0
var _cords: Array[PackedVector3Array] = []
var _cords_were: Array[PackedVector3Array] = []
var _strands: Array[MeshInstance3D] = []
## The tick the cords have been swung for.
var _swung: int = -1


## `e` is the clip's event: `bones` it is on, `for` how many ticks, `size`,
## and for water `drop`, how many ticks of that it takes to fall.
static func on(body: FighterRig, e: Dictionary) -> FxSceneTrail:
	var out := FxSceneTrail.new()
	out.fighter = body.fighter
	out.rig = body
	out._trade = body.fighter.element.id
	out._began = Stepped.tick()
	out._ends = out._began + int(e["for"])
	out._drop = int(e.get("drop", LETS_GO))
	out._big = float(e.get("size", 1.0))
	var limbs: Array[StringName] = []
	limbs.assign(e["bones"])
	out.bones = limbs
	if out._trade == &"fire":
		out._long = 9
		out.width = 0.33
	else:
		# Hands move slowly here and with a purpose: long ribbons show the way
		# they have come.
		out._long = Bodies.MOST
		out.full_at = 1.7
		out.width = 0.24 * out._big
		# From close by, a ribbon that does not come to a point is a hose.
		out.blunt = 0.06
	return out


func _ready() -> void:
	super()
	if _trade != &"water":
		return
	for i: int in bones.size():
		var cord := PackedVector3Array()
		cord.resize(LINKS)
		cord.fill(_off_the_palm(i))
		_cords.append(cord)
		_cords_were.append(cord.duplicate())
		var strand: MeshInstance3D = Paint.node(null, WaterFx.paint(i * 11 + _began + 5, 6.0, 0.10))
		strand.visible = false
		add_child(strand)
		_strands.append(strand)


## The scene that brought it has ended.
func leave() -> void:
	if _over < 0:
		_over = Stepped.tick()


func _is_over() -> bool:
	return Stepped.tick() >= _ends


func burns(which: int) -> float:
	var now: float = Stepped.moment()
	var alive: float = clampf((now - _began + 2.0) / CATCHES, 0.0, 1.0) * clampf((_ends - now) / DIES, 0.0, 1.0)
	if bones[which] in [&"foot_l", &"foot_r"]:
		return super.burns(which) * alive * _big
	# By the face it burns small.
	var out: float = smoothstep(TUCKED.x, TUCKED.y, _paths[which].seen().distance_to(rig.point(&"chest")))
	return lerpf(PILOT, 0.85, out) * alive * _big


func _goes(path: PackedVector3Array) -> float:
	var long: float = 0.0
	for i: int in range(1, path.size()):
		long += path[i].distance_to(path[i - 1])
	return long


# ---- water ------------------------------------------------------------------------

func _draw_on(long: float) -> void:
	if _trade == &"water":
		for t: int in clampi(Stepped.tick() - _swung, 0, 4) if _swung >= 0 else 1:
			_swing()
		_swung = Stepped.tick()
	super(long)
	if _over >= 0:
		for strand: MeshInstance3D in _strands:
			WaterFx.wear(strand, Stepped.age(_over) / DRY)


## Just off the palm and past the middle of the fingers, so that the hand is
## seen to lead the water and is not inside it.
func _off_the_palm(which: int) -> Vector3:
	var hand: Transform3D = rig.body.solver.at[RigSolver.NAMES.find(bones[which])]
	return rig.body.global_transform * (hand * Vector3(0, -0.13, -0.075))


## One tick of every cord: each link goes on the way it was going, sinks a
## little, sways as if there were life in it, and stays by the link before it.
func _swing() -> void:
	var now: int = Stepped.tick()
	var loose: bool = _over >= 0 or now >= _ends - _drop
	var link: float = LINK * clampf((now - _began + 1.0) / DRAWN_OUT, 0.02, 1.0)
	var low: float = rig.fighter.pos.y + 0.03
	for i: int in _cords.size():
		var at: PackedVector3Array = _cords[i]
		var was: PackedVector3Array = _cords_were[i]
		for k: int in LINKS:
			var goes: Vector3 = (at[k] - was[k]) * (1.0 if loose else 1.0 - DRAGS)
			was[k] = at[k]
			var pull := Vector3(0, -FALLS, 0)
			if not loose:
				pull = Vector3(4.0 * sin(now * 0.10 + k * 0.30 + i * 2.0), -WEIGHT, 4.0 * cos(now * 0.083 + k * 0.27 + i))
			at[k] += goes + pull * Sim.DT * Sim.DT
		if not loose:
			at[0] = _off_the_palm(i)
		for pass_number: int in 5:
			for k: int in range(1, LINKS):
				var apart: Vector3 = at[k] - at[k - 1]
				var far: float = apart.length()
				if far < 0.0001:
					continue
				var over: Vector3 = apart * ((far - link) / far)
				if k == 1 and not loose:
					at[k] -= over
				else:
					at[k - 1] += over * 0.5
					at[k] -= over * 0.5
		var before: Vector3 = at[0]
		for k: int in range(1, LINKS - 1):
			var here: Vector3 = at[k]
			at[k] = here.lerp((before + at[k + 1]) * 0.5, STIFF)
			before = here
		for k: int in LINKS:
			at[k].y = maxf(at[k].y, low)
		_cords[i] = at
		_cords_were[i] = was


## The cord as it is between the last tick and this one, brought up to where
## the palm is by now.
func _cord(which: int) -> PackedVector3Array:
	var out := PackedVector3Array()
	var part: float = Stepped.part()
	for k: int in LINKS:
		out.append(_cords_were[which][k].lerp(_cords[which][k], part))
	if _over < 0 and Stepped.tick() < _ends - _drop:
		var off: Vector3 = _off_the_palm(which) - out[0]
		for k: int in LINKS:
			out[k] += off * pow(1.0 - float(k) / (LINKS - 1), 3.0)
	return out


func _ribbon(mi: MeshInstance3D, which: int, long: float) -> void:
	if _trade != &"water":
		super(mi, which, long)
		return
	var at: PackedVector3Array = _cord(which)
	var n: int = LINKS
	var strand: MeshInstance3D = _strands[which]
	var grown: float = clampf(Stepped.since(_began) / DRAWN_OUT, 0.0, 1.0)
	mi.visible = grown > 0.1
	strand.visible = mi.visible
	if not mi.visible:
		return
	var radii := PackedFloat32Array()
	var foam := PackedFloat32Array()
	var wound := PackedVector3Array()
	var thin := PackedFloat32Array()
	var bare := PackedFloat32Array()
	for k: int in n:
		var u: float = float(k) / (n - 1)
		# A point at the palm, full a hand's length on, and drawn out to nothing.
		var full: float = smoothstep(-0.04, 0.22, u) * pow(1.0 - u, 0.6)
		radii.append(CORD * _big * full * sqrt(grown) + 0.003)
		foam.append(0.55 * smoothstep(0.72, 1.0, u))
		var run: Vector3 = (at[mini(k + 1, n - 1)] - at[maxi(k - 1, 0)]).normalized()
		var side: Vector3 = run.cross(Vector3.RIGHT if absf(run.x) < 0.8 else Vector3.UP).normalized()
		var turn: float = u * TAU * 1.7 - Stepped.moment() * 0.17 + which * 2.0
		wound.append(at[k] + (side * cos(turn) + run.cross(side) * sin(turn)) * 0.052 * _big * grown * sin(PI * minf(u * 1.15, 1.0)))
		thin.append(STRAND * _big * sin(PI * clampf(u, 0.02, 0.98)) + 0.002)
		bare.append(0.35)
	Bodies.along(mi, at, radii, foam)
	Bodies.along(strand, wound, thin, bare)
