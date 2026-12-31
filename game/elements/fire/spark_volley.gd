extends ProjectileMove
## Spark Volley, the Emberwright's special: four darts thrown while walking
## in. It cannot be thrown walking away, and the last dart bursts.
##
## params: count, interval (see ProjectileMove),
## burst (float): how wide the last one bursts, metres across,
## burst_knockback (float).

const Forward: Script = preload("res://game/elements/fire/forward_strike.gd")


func released(shot: Projectile) -> void:
	if t < settles_at() - data.active:
		return
	shot.bursts = float(data.params["burst"]) * 0.5
	shot.hit.knockback = float(data.params["burst_knockback"])


func control_velocity(inp: InputRecord) -> Vector2:
	return Forward.onward(inp.move, fighter.facing) * fighter.walk_speed() * fighter.run_scale() * move_scale()
