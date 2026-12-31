class_name DashMove
extends MoveBehaviour
## Generic mobility: cover `reach` metres in `active` ticks along the stick,
## or forward if the stick is centred. Each element replaces this with its
## own way of moving.

var _dir: Vector2 = Vector2.ZERO


func begin(inp: InputRecord) -> void:
	super(inp)
	_dir = inp.move.normalized() if inp.move.length_squared() > 0.04 else fighter.facing
	fighter.world.fire_cue(&"dash", fighter.pos, fighter.element.id if fighter.element != null else &"",
		{"facing": _dir})
	fighter.world.ground.dash(fighter, data)


func control_velocity(inp: InputRecord) -> Vector2:
	if t >= data.startup and t < data.startup + data.active:
		return _dir * (data.reach / (maxi(data.active, 1) * Sim.DT))
	if t >= data.startup + data.active:
		# It comes out running, not standing.
		return inp.move * fighter.walk_speed() * Fighter.RUN_SCALE
	return Vector2.ZERO
