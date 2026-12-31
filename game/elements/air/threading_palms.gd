extends ProjectileMove
## Threading Palms: a crescent of wind off each open palm, and the feet never
## stay where it was thrown from. Squared up to somebody near, each one goes
## round them; otherwise it is a step to the side. The stick chooses which
## way, and going in or out as well makes the circle tighter or wider.
##
## params:
##   step_degrees (float): how far round, and step_most (float), the longest
##     that may be along the ground, metres
##   step_ticks (int), aside (float): metres of the step to the side
##   round_within (float): how near somebody has to be to be gone round

## They come no closer than this by leaning in.
const NEAREST: float = 1.2
## Only somebody this near the aim is gone round, in degrees.
const WITHIN: float = 25.0
## The same for who a palm is meant for, past this many metres.
const WITHIN_FAR: float = 10.0
const NEAR: float = 3.5
## It is sent at them if that is no further than this off the aim, in degrees.
const TURNS_MOST: float = 45.0

var _way: float = 1.0
var _aside: bool = false
var _meant: Fighter
## The pace they came in with, for a step to the side to run on from.
var _pace: Vector2 = Vector2.ZERO


func begin(inp: InputRecord) -> void:
	super(inp)
	var lean: float = fighter.facing.orthogonal().dot(inp.move)
	var ticks: int = int(data.params["step_ticks"])
	var about: Fighter = fighter.in_front(float(data.params["round_within"]), WITHIN) if inp.squared else null
	_aside = about == null
	_pace = fighter.glide
	_meant = fighter.in_front(NEAR, WITHIN)
	if _meant == null:
		_meant = fighter.in_front(data.reach, WITHIN_FAR)
	if absf(lean) > 0.3:
		_way = signf(lean)
	elif _aside:
		# Nobody to go round: the feet weave from one side to the other, but
		# never in behind the stone somebody is leaning out from.
		_way = -_way
		if not _open_side(_way) and _open_side(-_way):
			_way = -_way
	if _aside:
		return
	var far: float = fighter.pos2().distance_to(about.pos2())
	var turn: float = minf(deg_to_rad(float(data.params["step_degrees"])), float(data.params["step_most"]) / maxf(far, NEAREST))
	var closer: float = inp.move.dot(fighter.facing) * fighter.walk_speed() * ticks * Sim.DT
	fighter.go_round(about, turn * _way, ticks, maxf(far - closer, minf(far, NEAREST)))


## Whether a step that way is on open floor and can still be thrown from.
func _open_side(way: float) -> bool:
	var c: CollisionWorld = fighter.world.collision
	var from: Vector2 = fighter.pos2()
	var to: Vector2 = from + fighter.facing.orthogonal() * way * float(data.params["aside"])
	return c.sweep_circle(from, to, Fighter.RADIUS * 0.9, Fighter.CHEST).is_empty() \
		and Projectile.flies_clear(c, to, to + fighter.facing * data.reach * 0.5, data.radius)


## The step does not carry a palm wide of whoever it was meant for.
func way() -> Vector2:
	if _meant == null or _meant.status == Fighter.Status.KO or fighter.world.ground.hides(_meant, fighter):
		return super()
	var at_them: Vector2 = (_meant.pos2() - fighter.pos2()).normalized()
	return at_them if absf(fighter.facing.angle_to(at_them)) < deg_to_rad(TURNS_MOST) else super()


func drives() -> bool:
	return _aside and t <= int(data.params["step_ticks"])


func control_velocity(inp: InputRecord) -> Vector2:
	if not drives():
		return super(inp)
	# Out and settled again, so that it runs into the walk either side.
	var share: float = float(t) / float(data.params["step_ticks"])
	return _pace.lerp(super(inp), share) + fighter.facing.orthogonal() * _way * float(data.params["aside"]) \
		/ (float(data.params["step_ticks"]) * Sim.DT) * (1.0 - cos(TAU * share))


func reset() -> void:
	super()
	_way = 1.0
	_meant = null
