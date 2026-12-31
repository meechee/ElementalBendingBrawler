class_name DashMove
extends MoveBehaviour
## Generic mobility: cover `reach` metres in `active` ticks along the stick,
## or forward if the stick is centred. Each element replaces this with its
## own way of moving. Between data.slips.x and data.slips.y nothing can hit.
##
## It can turn into an attack from half way, and at once when a blow has just
## gone past, so a dodge is the start of an answer.
##
## params: steer (float, 0): how many degrees either way the stick can bend it
## after it has set off.

const ATTACK_AFTER: float = 0.5
## It sets off this much faster than it averages, and slows as much below by
## the end, so it bursts away and flows into the run.
const BURST: float = 0.35

var _dir: Vector2 = Vector2.ZERO
var _set_off: Vector2 = Vector2.ZERO


func begin(inp: InputRecord) -> void:
	super(inp)
	_dir = inp.move.normalized() if inp.move.length_squared() > 0.04 else fighter.facing
	_set_off = _dir
	fighter.world.fire_cue(&"dash", fighter.pos, fighter.element.id if fighter.element != null else &"",
		{"facing": _dir, "slot": fighter.slot})
	fighter.world.ground.dash(fighter, data)


func drives() -> bool:
	return true


func opens_at(next: StringName) -> int:
	if next == Sim.SLOT_MOBILITY:
		return total_ticks()
	if next == Links.WALK or next == Sim.SLOT_GUARD:
		return settles_at()
	return data.startup + (Links.LEAST if fighter.landed else ceili(data.active * ATTACK_AFTER))


func control_velocity(inp: InputRecord) -> Vector2:
	if t >= data.startup and t < data.startup + data.active:
		_steer(inp)
		var gone: float = float(t - data.startup) / maxi(data.active - 1, 1)
		return _dir * (data.reach / (maxi(data.active, 1) * Sim.DT)) * (1.0 + BURST * (1.0 - 2.0 * gone))
	if t >= data.startup + data.active:
		# It comes out running, not standing.
		return inp.move * fighter.walk_speed() * Fighter.RUN_SCALE
	# The pace they had carries them into it.
	return fighter.glide.lerp(_dir * fighter.walk_speed(), 0.35)


## Lean the glide towards the stick, as far as it bends.
func _steer(inp: InputRecord) -> void:
	var most: float = deg_to_rad(float(data.params.get("steer", 0.0)))
	if most <= 0.0 or inp.move.length_squared() < 0.04:
		return
	var want: float = clampf(_set_off.angle_to(inp.move), -most, most)
	var now: float = _set_off.angle_to(_dir)
	_dir = _set_off.rotated(move_toward(now, want, 2.0 * most / maxi(data.active, 1)))
	fighter.facing = _dir
