extends DashMove
## The Galewright's dodge, which is two. With the stick pushed it is the
## Circle Slip: low and quick, round whoever they are squared up to, or
## straight off with nobody marked. With the stick at rest it is the Updraft:
## straight up out of reach, and a short glide down.
##
## params:
##   updraft (MoveData): the other one. Its reach is how high it goes; its
##     params rises, hangs (int): ticks on the way up, and ticks up there
##   marks_within (float): how far off somebody can be and still be gone round

const WITHIN: float = 25.0
const NEAREST: float = 1.2
## How much of the height is lost while it hangs.
const SINKS: float = 0.2

var _up: bool = false


func begin(inp: InputRecord) -> void:
	_up = inp.move.length_squared() <= 0.04
	if _up:
		_begin_updraft(inp)
		return
	super(inp)
	var about: Fighter = fighter.in_front(float(data.params["marks_within"]), WITHIN) if inp.squared else null
	if about == null:
		return
	var far: float = maxf(fighter.pos2().distance_to(about.pos2()), 0.5)
	var towards: Vector2 = (about.pos2() - fighter.pos2()) / far
	fighter.go_round(about, _dir.dot(towards.orthogonal()) * data.reach / maxf(far, NEAREST), data.startup + data.active,
		maxf(far - _dir.dot(towards) * data.reach, minf(far, NEAREST)))


func _begin_updraft(inp: InputRecord) -> void:
	t = 0
	active = true
	data = data.params["updraft"]
	fighter.world.fire_cue(&"updraft", fighter.pos, fighter.element.id, {"slot": fighter.slot, "facing": fighter.facing, "data": data})


func rises() -> bool:
	return _up


func drives() -> bool:
	return not _up


func opens_at(next: StringName) -> int:
	# Whatever they throw comes off their feet, so they have to be down.
	return settles_at() if _up else super(next)


func control_velocity(inp: InputRecord) -> Vector2:
	if not _up:
		return super(inp)
	return inp.move * fighter.walk_speed() * (data.move_scale if t < data.startup else 1.0)


func flies() -> bool:
	return _up and height() > 0.0


## Up in a burst, a moment of sinking slowly, and down.
func height() -> float:
	if not _up:
		return -1.0
	var at: int = t - data.startup
	var up: int = int(data.params["rises"])
	var hangs: int = int(data.params["hangs"])
	if at <= 0 or at >= data.active:
		return 0.0
	if at <= up:
		return data.reach * (1.0 - pow(1.0 - float(at) / up, 2.0))
	if at <= up + hangs:
		return data.reach * (1.0 - SINKS * pow(float(at - up) / hangs, 2.0))
	var falls: float = float(at - up - hangs) / (data.active - up - hangs)
	return data.reach * (1.0 - SINKS) * (1.0 - pow(falls, 1.4))
