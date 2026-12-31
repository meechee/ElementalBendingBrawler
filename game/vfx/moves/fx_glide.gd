class_name FxGlide
extends Node3D
## Slipstream: a film of water laid along the floor under a Tidewright who
## skims it, a wake that parts from their heels to both sides, and a low curl
## of spray that stays behind them.

const LONG: int = 15
const DRY: float = 4.0

var fighter: Fighter
var _way := Traced.new()
var _film: MeshInstance3D
var _wakes: Array[MeshInstance3D] = []
var _curl: MeshInstance3D
var _over: int = -1


static func behind(who: Fighter) -> FxGlide:
	var g := FxGlide.new()
	g.fighter = who
	return g


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_film = WaterFx.body(23, 6.0)
	for i: int in 2:
		_wakes.append(WaterFx.body(31 + i * 6, 8.0))
	_curl = WaterFx.body(12, 9.0)
	for mi: MeshInstance3D in [_film, _curl] + _wakes:
		add_child(mi)


func _process(_delta: float) -> void:
	if _over < 0:
		_follow()
	if _over < 0:
		return
	var age: float = Stepped.age(_over)
	if age >= DRY or age < 0.0:
		queue_free()
		return
	for mi: MeshInstance3D in [_film, _curl] + _wakes:
		WaterFx.wear(mi, (0.1 + age / DRY) * (1.0 if mi == _film else 1.6))


func _follow() -> void:
	if fighter == null or not is_instance_valid(fighter):
		queue_free()
		return
	var now: int = Stepped.tick()
	if fighter.current_slot != Sim.SLOT_MOBILITY or fighter.is_knocked_out():
		_over = now
		return
	_way.mark(MoveFx.seen_at(fighter))
	_way.keep(LONG)
	var path: PackedVector3Array = _way.points(LONG - 1.0, LONG)
	if path[0].distance_to(path[-1]) < 0.4:
		return
	var beat: float = Stepped.picture()
	var middle := PackedVector3Array()
	var edges: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array()]
	var curl := PackedVector3Array()
	var n: int = path.size()
	for i: int in n:
		var k: int = n - 1 - i
		var along: Vector3 = (path[mini(k + 1, n - 1)] - path[maxi(k - 1, 0)]).normalized()
		var side: Vector3 = along.cross(Vector3.UP).normalized()
		var u: float = float(i) / (n - 1)
		var at: Vector3 = path[k] * Vector3(1, 0, 1)
		middle.append(at + side * 0.05 * sin(i * 0.8 + beat * 0.5) + Vector3(0, 0.03, 0))
		for e: int in 2:
			var out: float = (0.16 + 0.74 * u * (2.0 - u) + 0.05 * sin(i * 1.1 + beat * 0.7 + e * 2.0)) * (1.0 if e == 0 else -1.0)
			edges[e].append(at + side * out + Vector3(0, 0.07 + 0.13 * sin(PI * u) * (0.7 + 0.3 * sin(i * 1.3 - beat * 0.9)), 0))
		if i < 8:
			curl.append(at + side * sin(i * 0.9 + beat * 0.8) * 0.26 - along * 0.15 + Vector3(0, 0.16 + 0.34 * sin(PI * i / 7.0), 0))
	Bodies.along(_film, middle, WaterFx.ribbon_radii(n, 0.74, 0.30), WaterFx.tip_foam(n, 0.12, 0.6), 0.08, Vector3.UP)
	for e: int in 2:
		Bodies.along(_wakes[e], edges[e], WaterFx.ribbon_radii(n, 0.28, 0.35), WaterFx.tip_foam(n, 0.20, 0.7))
	if curl.size() > 3:
		Bodies.along(_curl, curl, WaterFx.ribbon_radii(curl.size(), 0.20, 0.4), WaterFx.tip_foam(curl.size(), 0.4))
