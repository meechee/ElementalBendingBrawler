extends SwingEffect
## Running Line: a ribbon of water let out of the hand. The first two lashes
## sweep across in front, the tip coming round last; the third is cast
## straight out, curls round whoever it meets and is hauled in again.

const POINTS: int = 18
## How far out the tip is, by drawing, as a share of the reach.
const OUT: Array[float] = [0.35, 1.0, 1.02, 0.98, 0.92]
const HAULED: Array[float] = [0.86, 1.0, 0.84, 0.62, 0.50]
## Where along it the ribbon has already let go of the hand.
const LET_GO: Array[float] = [0.0, 0.0, 0.16, 0.50, 0.86]
const WEAR: Array[float] = [0.0, 0.0, 0.08, 0.45, 0.85, 1.0]
## How far to the side somebody may stand and still be who it goes for, how
## far past them it swings, and the shortest it is let out.
const WITHIN: float = 60.0
const PAST: float = 1.1
const LEAST: float = 2.2
## How big the spray off the tip is, next to the splash of a hit.
const CRACK: float = 0.42
## Smaller strokes that peel off the ribbon: where along it, tip to hand, how
## long each is as a share of the reach, and to which side it curls.
const PEELS: Array[Vector3] = [Vector3(0.16, 0.30, 1.0), Vector3(0.36, 0.24, -1.0)]
const PEEL_POINTS: int = 8

var _ribbon: MeshInstance3D
var _strand: MeshInstance3D
var _peels: Array[MeshInstance3D] = []
var _cracked: bool = false
var _lash: int = 0
var _side: float = 1.0
## Whoever is there to be lashed, and how far out this one goes: past them and
## no further, or as far as it can when there is nobody.
var _who: Fighter
var _reach: float = 0.0


func _build() -> void:
	drawings = 5
	_lash = int(data.params.get("lash", 0))
	# The first comes round from the right, the second back from the left.
	_side = -1.0 if _lash == 1 else 1.0
	_ribbon = WaterFx.body(_lash * 5 + 1, 9.0)
	add_child(_ribbon)
	_strand = WaterFx.body(_lash * 5 + 3, 12.0)
	add_child(_strand)
	for i: int in PEELS.size():
		var peel: MeshInstance3D = WaterFx.body(_lash * 5 + 11 + i * 4, 10.0)
		WaterFx.fine(peel)
		add_child(peel)
		_peels.append(peel)


## Who it is for and how much ribbon that takes.
func _measure() -> void:
	_reach = data.reach
	if fighter == null or fighter.world == null:
		return
	_who = fighter.in_front(data.reach + Fighter.RADIUS, WITHIN)
	if _who != null and _lash < 2:
		_reach = clampf(fighter.pos2().distance_to(_who.pos2()) + PAST, LEAST, data.reach)


func _show(age: float) -> void:
	if _reach <= 0.0:
		_measure()
	var line: PackedVector3Array = _line(age)
	var thick: float = (0.46 if _lash < 2 else 0.50) * (1.0 - 0.10 * age)
	Bodies.along(_ribbon, line, WaterFx.ribbon_radii(POINTS, thick, 0.62), WaterFx.tip_foam(POINTS), 0.65)
	WaterFx.wear(_ribbon, Stepped.along(WEAR, age))
	# A thinner one wound round it, a little ahead.
	var wound := PackedVector3Array()
	for i: int in POINTS:
		var u: float = float(i) / (POINTS - 1)
		var turn: float = u * TAU * 1.6 - age * 2.2
		wound.append(line[i] + Vector3(cos(turn) * 0.6, sin(turn), 0) * thick * (0.55 + 0.35 * sin(PI * u)) * minf(1.0, u * 4.0 + 0.2))
	Bodies.along(_strand, wound, WaterFx.ribbon_radii(POINTS, 0.18, 0.4), WaterFx.tip_foam(POINTS, 0.18, 0.7))
	WaterFx.wear(_strand, Stepped.along(WEAR, age + 0.5))
	for i: int in PEELS.size():
		_peel(i, line, age)
	# Whoever it hits is seen through it.
	if is_instance_valid(_who):
		for mi: MeshInstance3D in [_ribbon, _strand] + _peels:
			Bodies.keep_clear(mi, _who, 0.75, 0.34)
	if age > 0.3 and not _cracked:
		_cracked = true
		_crack(line[0])


## A hooked stroke that leaves the ribbon the way it is running and curls off
## it, longer as the lash opens out.
func _peel(i: int, line: PackedVector3Array, age: float) -> void:
	var at: float = PEELS[i].x * (POINTS - 1)
	var root: Vector3 = line[int(at)].lerp(line[int(at) + 1], at - floorf(at))
	var way: Vector3 = (line[int(at)] - line[int(at) + 2]).normalized()
	var off: Vector3 = (Vector3.UP * PEELS[i].z + way.cross(Vector3.UP) * 0.5 * _side).normalized()
	var long: float = _reach * PEELS[i].y * (1.0 if _lash < 2 else 0.7) * Stepped.along([0.35, 0.85, 1.0, 1.1, 1.15], age)
	var out := PackedVector3Array()
	for k: int in PEEL_POINTS:
		var s: float = 1.0 - float(k) / (PEEL_POINTS - 1)
		# Straight on at first, then round and back on itself at the tip.
		var turn: float = s * s * 1.7
		out.append(root + (way * sin(turn) / 1.7 + off * (1.0 - cos(turn)) / 1.7 * 0.8) * long + way * long * 0.35 * s * (1.0 - s))
	Bodies.along(_peels[i], out, WaterFx.ribbon_radii(PEEL_POINTS, 0.20 - 0.04 * i, 0.72), WaterFx.tip_foam(PEEL_POINTS, 0.1, 0.0))
	WaterFx.wear(_peels[i], Stepped.along(WEAR, age + 0.35))


## Where the tip cracks, drops are flung on the way it was going. Whoever it
## hits has a splash of their own.
func _crack(tip: Vector3) -> void:
	if not is_inside_tree() or _who != null and is_instance_valid(_who) and _who.status == Fighter.Status.HITSTUN:
		return
	var on := Vector3(-0.8 * _side if _lash < 2 else 0.0, 0.25, -0.7)
	var spray: FxSplash = FxSplash.make(CRACK, _lash * 7 + Stepped.tick(), global_basis * on, false)
	get_parent().add_child(spray)
	spray.global_position = to_global(tip)


## The centre line, tip first, in the fighter's own space.
func _line(age: float) -> PackedVector3Array:
	var from: Vector3 = from_hand(&"hand_l" if _lash == 1 else &"hand_r", Vector3(0.18 * _side, Fighter.CHEST, -0.45))
	var loose: float = Stepped.along(LET_GO, age)
	var out := PackedVector3Array()
	for i: int in POINTS:
		# u runs from the tip to the hand; s is how far from the hand.
		var s: float = lerpf(1.0, loose, float(i) / (POINTS - 1))
		out.append(_cast(from, s, age) if _lash == 2 else _sweep(from, s, age))
	return out


## Out along a curve whose far end is still coming round when the near end
## has already passed.
func _sweep(from: Vector3, s: float, age: float) -> Vector3:
	var reach: float = _reach * Stepped.along(OUT, age)
	var hand_at: float = Stepped.along([6.0, -10.0, -24.0, -32.0, -36.0], age)
	var lag: float = Stepped.along([44.0, 36.0, 14.0, -6.0, -16.0], age)
	var a: float = deg_to_rad(hand_at + lag * s * s) * _side
	var wave: float = sin(s * 7.0 - age * 1.9) * 0.34 * s * (1.2 - 0.5 * s)
	var there := Vector3(sin(a), 0.0, -cos(a)) * reach * s
	there += Vector3(cos(a), 0.0, sin(a)) * wave
	# The first falls from high to low as it crosses, the second climbs.
	var tilt: float = Stepped.along([0.75, 0.30, -0.25, -0.50, -0.60], age) * (1.0 if _lash == 0 else -0.8)
	there.y = cos(s * 5.5 + age * 1.3) * 0.22 * s + lerpf(0.0, Fighter.CHEST - from.y + tilt * 0.9, s * s)
	return from * (1.0 - s * 0.6) * Vector3(1, 0, 1) + Vector3(0, from.y, 0) + there


## Where the end of the third one is: on whoever it caught, wherever they are
## dragged, or out at the end of its reach.
func _caught(age: float) -> Vector3:
	if _who != null and is_instance_valid(_who) and is_inside_tree() \
			and (age < 1.0 or _who.status == Fighter.Status.HITSTUN or _who.is_knocked_out()):
		var at: Vector3 = to_local(_who.chest())
		at.y -= 0.12
		return at * Vector3(0.9, 1.0, 0.9) if age < 0.3 else at
	return Vector3(0, Fighter.CHEST - 0.12, -data.reach * Stepped.along(HAULED, age) * 0.94)


## Straight out, then a turn round whoever is there, drawn in.
func _cast(from: Vector3, s: float, age: float) -> Vector3:
	var there: Vector3 = _caught(age)
	var coil: float = 0.22 if age > 0.3 else 0.0
	if s > 1.0 - coil:
		var turn: float = (s - (1.0 - coil)) / coil * TAU * 0.9
		return there + Vector3(sin(turn) * 0.42, 0.24 * turn / TAU, 0.42 - cos(turn) * 0.42)
	var u: float = s / maxf(1.0 - coil, 0.01)
	var slack: float = Stepped.along([0.36, 0.14, 0.26, 0.40, 0.46], age)
	var on: Vector3 = from.lerp(there, u)
	on.x += sin(u * TAU * 1.1 + age * 1.6) * slack * sin(PI * u)
	on.y += cos(u * TAU * 0.9 + age) * slack * 0.6 * sin(PI * u)
	return on
