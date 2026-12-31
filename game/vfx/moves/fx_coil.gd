class_name FxCoil
extends Node3D
## An element wound round a fighter: one broad band that starts as a ring on
## the floor and climbs round the whole of them to the shoulder, with a
## thinner one half a turn behind it. It winds up from the floor as they
## gather, turns with them while they hold it, and opens out and lets go when
## the blow does. A Galewright's is wind and a Tidewright's is water.

const POINTS: int = 28
## Drawings it takes to wind up, and to let go.
const WINDS_UP: float = 3.0
const LETS_GO: float = 4.0
## How far out it stands at the floor, the hips and the shoulder, metres.
const OUT: Array[float] = [1.15, 1.02, 0.82, 0.62, 0.50]

var who: Fighter
## The move it belongs to: it lets go when that strikes or is cut short.
var move: MoveBehaviour
## Turns from the floor to the top, how high the top is, and how broad it is
## across at its broadest.
var turns: float = 1.7
var high: float = 1.42
var broad: float = 0.46
## Which way round it goes, 1 or -1, and how fast, radians a second.
var way: float = 1.0
var speed: float = 9.0
## Keep it wound until the move is over, for a dodge, and not only until the
## blow.
var stays: bool = false
## Made of water, which hides what is behind it, and not of wind.
var wet: bool = false
## For an entrance or a win, which is no move: the tick it lets go on. -1 for
## a coil that belongs to a move.
var until: int = -1
var _bands: Array[MeshInstance3D] = []
var _born: int = 0
var _over: int = -1
var _picture: float = -1.0
var _at := Vector3.ZERO


static func round_of(fighter: Fighter, across: float = 0.46, wound: float = 1.7, top: float = 1.42) -> FxCoil:
	var out := FxCoil.new()
	out.who = fighter
	out.move = fighter.current
	out.wet = fighter.element != null and fighter.element.id == &"water"
	out.broad = across
	out.turns = wound
	out.high = top
	return out


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_born = Stepped.tick()
	for i: int in 2:
		var mi: MeshInstance3D = WaterFx.body(_born + i * 31, 5.0) if wet else WindFx.body(_born + i * 31, 7.0, [0.45, 0.30][i])
		add_child(mi)
		_bands.append(mi)
	_draw()


func let_go() -> void:
	if _over < 0:
		_over = Stepped.tick()


## The scene that brought it has ended.
func leave() -> void:
	let_go()


func _is_over() -> bool:
	if not is_instance_valid(who):
		return true
	if until >= 0:
		return Stepped.tick() >= until
	return who.current != move or who.status != Fighter.Status.MOVE or (move != null and not stays and move.phase() > 0)


func _process(delta: float) -> void:
	if _over < 0 and _is_over():
		let_go()
	if is_instance_valid(who):
		# It goes where they go, but does not jump there.
		var there: Vector3 = who.get_global_transform_interpolated().origin if who.is_inside_tree() else who.pos
		_at = there if _picture < 0 or _over < 0 else _at.lerp(there, 1.0 - pow(0.7, delta * Sim.TICK_RATE))
		position = _at
	if Stepped.picture() != _picture:
		_draw()


func _draw() -> void:
	_picture = Stepped.picture()
	var to_go: float = 1.0 - clampf(Stepped.age(_born) / WINDS_UP, 0.0, 1.0)
	var up: float = 1.0 - to_go * to_go
	var gone: float = 0.0
	if _over >= 0:
		gone = Stepped.age(_over) / LETS_GO
		if gone >= 1.0 or gone < 0.0:
			queue_free()
			return
	var spin: float = Stepped.since(_born) * Sim.DT * speed
	for i: int in _bands.size():
		var points := PackedVector3Array()
		# The head leads: it is the end that has climbed highest.
		var top: float = up * (1.0 if i == 0 else 0.82)
		var foot: float = lerpf(0.0, 0.55, gone)
		for k: int in POINTS:
			var u: float = lerpf(top, foot * top, float(k) / (POINTS - 1))
			var a: float = way * (u * turns * TAU + spin + PI * i)
			var r: float = Stepped.along(OUT, u * (OUT.size() - 1)) * (1.0 if i == 0 else 1.14) * (1.0 + 0.9 * sqrt(gone))
			points.append(Vector3(sin(a) * r, 0.10 + u * u * (3.0 - 2.0 * u) * high * (1.0 + 0.35 * gone), -cos(a) * r))
		var across: float = broad * (1.0 if i == 0 else 0.42) * (1.0 - 0.3 * gone) * Stepped.opens(_born)
		if wet:
			Bodies.along(_bands[i], points, WaterFx.ribbon_radii(POINTS, across, 0.35), WaterFx.tip_foam(POINTS, 0.18, 0.8))
			WaterFx.wear(_bands[i], gone)
		else:
			Bodies.along(_bands[i], points, WindFx.taper(POINTS, across, 0.62), WindFx.thinning(POINTS, 0.6, 0.7))
			WindFx.wear(_bands[i], gone)
			Bodies.keep_clear(_bands[i], who)
