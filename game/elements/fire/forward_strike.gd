extends StrikeMove
## An Emberwright's close attack. The body goes with it, towards the aim,
## from the wind-up until the blow is over, and stops short of whoever is
## there. No stick can carry it backwards.
##
## params: carries (float): metres the body goes; carried_by (int): the tick it
## has gone them by, when that is before the blow is over.

## How far apart it leaves the two of them, middle to middle.
const STOPS_AT: float = 1.35
## It sets off this much faster than it averages and ends as much slower.
const BURST: float = 0.4

var _speed: float = 0.0
var _from: int = 0
var _to: int = 0


func begin(inp: InputRecord) -> void:
	super(inp)
	_from = data.startup / 3
	_to = int(data.params.get("carried_by", data.startup + data.active))
	var far: float = float(data.params["carries"])
	var target: Fighter = fighter.in_front(far + data.reach, CLOSES_WITHIN)
	if target != null:
		far = clampf(target.pos2().distance_to(fighter.pos2()) - STOPS_AT, 0.0, far)
	_speed = far / ((_to - _from) * Sim.DT)


func drives() -> bool:
	return _speed > 0.0 and t >= _from and t < _to


func control_velocity(inp: InputRecord) -> Vector2:
	if drives():
		var gone: float = float(t - _from) / (_to - _from - 1)
		return fighter.facing * _speed * (1.0 + BURST * (1.0 - 2.0 * gone))
	return onward(inp.move, fighter.facing) * fighter.walk_speed() * fighter.run_scale() * move_scale()


## What is left of the stick when it may not take them back.
static func onward(stick: Vector2, facing: Vector2) -> Vector2:
	return stick - facing * minf(stick.dot(facing), 0.0)
