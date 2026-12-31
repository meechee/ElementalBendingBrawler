extends StrikeMove
## Threading Palms, simple version: a puff of air off the palm. Each one that
## lands carries the Galewright a step around the target, so three in a row
## end up behind them.
##
## params: step_degrees (float, 30)

func on_hit(target: Fighter, _result: HitInfo.Result) -> void:
	var w: SimWorld = fighter.world
	var from_target: Vector2 = fighter.pos2() - target.pos2()
	if from_target.length() < 0.05:
		return
	# Step the way the stick leans; with no lean, always the same way round.
	var side: float = fighter.facing.orthogonal().dot(fighter.input.move)
	var turn: float = deg_to_rad(float(data.params.get("step_degrees", 30.0))) * (-1.0 if side > 0.3 else 1.0)
	var want: Vector2 = target.pos2() + from_target.rotated(turn)
	# Slide there through the world, so cover and the arena wall still stop it.
	var arrived: Vector2 = w.collision.move_circle(fighter.pos2(), want - fighter.pos2(), Fighter.RADIUS, fighter.pos.y)
	fighter.set_pos2(arrived)
	var to_target: Vector2 = target.pos2() - arrived
	if to_target.length() > 0.05:
		fighter.facing = to_target.normalized()
