class_name FxWindTrail
extends Node3D
## The way something has gone through the air, drawn as thin lines of wind
## behind it: off the horns of a thrown crescent, off a body that slips round
## or goes up. When it stops the lines stay where they are and thin out.

const DRY: float = 3.0
## The most of its path that a line can run through.
const MOST: int = 24
const WANDERS: float = 0.13

var what: Node3D
## Where on it the lines come from, in its own space.
var from := PackedVector3Array()
var thick: float = 0.10
## Ticks of its path that are drawn, and ticks it is followed for: -1, while
## it lasts.
var long: int = 14
var lasts: int = -1
## Radians a tick the lines go round what they come off, for a body that
## turns as it goes.
var spins: float = 0.0
## Follow only while this fighter's dodge lasts.
var dodge_of: Fighter
var seed_value: int = 0

var _paths: Array[PackedVector3Array] = []
var _drawn: Array[MeshInstance3D] = []
var _born: int = 0
var _last_tick: int = -1
var _picture: int = -1
var _over: int = -1


static func behind(moving: Node3D, points: PackedVector3Array, across: float, ticks: int, any_seed: int) -> FxWindTrail:
	var out := FxWindTrail.new()
	out.what = moving
	out.from = points
	out.thick = across
	out.long = mini(ticks, MOST)
	out.seed_value = any_seed
	return out


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_born = Stepped.tick()
	for i: int in from.size():
		var mi: MeshInstance3D = WindFx.body(seed_value + i * 11, 6.0, 0.38)
		mi.visible = false
		add_child(mi)
		_drawn.append(mi)
		_paths.append(PackedVector3Array())


func _process(_delta: float) -> void:
	if _over < 0:
		_follow()
	if _over < 0:
		return
	var age: float = Stepped.age(_over)
	if age >= DRY or age < 0.0:
		queue_free()
		return
	for mi: MeshInstance3D in _drawn:
		WindFx.wear(mi, 0.2 + 0.8 * age / DRY)


func _follow() -> void:
	var now: int = Stepped.tick()
	if now == _last_tick:
		return
	_last_tick = now
	if not is_instance_valid(what) or not what.is_inside_tree() or (lasts >= 0 and now - _born >= lasts) \
			or (is_instance_valid(dodge_of) and dodge_of.current_slot != Sim.SLOT_MOBILITY):
		_over = now
		return
	for i: int in from.size():
		_paths[i].append(what.global_transform * from[i].rotated(Vector3.UP, spins * (now - _born)))
		# No two of them are the same length.
		if _paths[i].size() > maxi(roundi(long * (0.62 + 0.38 * DrawnFx.rnd(seed_value, i))), 6):
			_paths[i].remove_at(0)
	if Stepped.picture() == _picture:
		return
	_picture = Stepped.picture()
	for i: int in from.size():
		# Evenly spread, or the band pinches where it stood still.
		var path: PackedVector3Array = WindFx.even(_paths[i])
		if path.size() < 4 or path[0].distance_to(path[-1]) < 0.3:
			continue
		path.reverse()
		var n: int = path.size()
		var side: Vector3 = (path[0] - path[n - 1]).cross(Vector3.UP).normalized()
		for k: int in n:
			# Air does not keep a line: it wanders more the older it is.
			var u: float = float(k) / (n - 1)
			var beat: float = k * 0.42 - _picture * 0.5 + i * 2.4
			path[k] += (side * sin(beat) + Vector3.UP * cos(beat * 0.8)) * WANDERS * u
		Bodies.along(_drawn[i], path, WindFx.taper(n, thick * (0.6 + 0.8 * DrawnFx.rnd(seed_value, i + 20)), 0.22), WindFx.thinning(n, 0.15, 1.0))
