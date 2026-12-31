class_name FxRush
extends FxWake
## The wake of a Stonewright's dash: thin lines of dust between the shin and
## the shoulder, where the body really went. They slide low, so none of it
## hangs above the head they had there. The puffs come off the paving they lift.

## The lines lie in a band this high above the feet, metres, and this far to
## either side.
const LOW: float = 0.30
const HIGH: float = 1.05
const WIDE: float = 0.26
## The burst is over once they are slower than this, metres a tick (6 m/s).
const SLOW: float = 0.10

var fighter: Fighter
var _path := PackedVector3Array([Vector3.ZERO])
## How far they had come at each point of it.
var _gone := PackedFloat32Array([0.0])
var _last_tick: int = -1
## How far they have come, and that as it is shown.
var _went: float = 0.0
var _smooth := Shown.new()


static func behind_of(who: Fighter, towards: Vector2, how_far: float) -> FxRush:
	var r := FxRush.new()
	r.fighter = who
	r.seed_value = who.world.tick * 7 + who.slot
	r.reach = how_far + 1.0
	r.behind = 0.30
	r.fine = 0.020
	r.broad = 0.045
	r.position = Vector3(who.pos.x, who.pos.y, who.pos.z)
	r.rotation.y = atan2(-towards.x, -towards.y)
	return r


func _process(delta: float) -> void:
	if _over < 0:
		_follow()
	if _over < 0:
		come = _smooth.at(_went)
	super(delta)


func _follow() -> void:
	if not is_instance_valid(fighter):
		stop(_went)
		return
	var now: int = Stepped.tick()
	if now == _last_tick:
		return
	_last_tick = now
	if fighter.current_slot != Sim.SLOT_MOBILITY or fighter.is_knocked_out():
		stop(_went)
		return
	var here: Vector3 = transform.affine_inverse() * fighter.pos
	var stepped: float = here.distance_to(_path[-1])
	if stepped < 0.01:
		return
	if stepped < SLOW and _went > 1.0:
		stop(_went)
		return
	_went += stepped
	_path.append(here)
	_gone.append(_went)


func _way(s: float) -> Vector3:
	var k: int = clampi(_gone.bsearch(s), 1, maxi(_gone.size() - 1, 1))
	if _path.size() < 2:
		return _path[0]
	return _path[k - 1].lerp(_path[k], clampf(inverse_lerp(_gone[k - 1], _gone[k], s), 0.0, 1.0))


func _beside(i: int, old: float) -> Vector3:
	var out: float = WIDE * (2.0 * rnd(seed_value, i + 200) - 1.0)
	return Vector3(out * (1.0 + 0.4 * old), lerpf(LOW, HIGH, fposmod(i * 0.618 + rnd(seed_value, 7), 1.0)), 0.0)
