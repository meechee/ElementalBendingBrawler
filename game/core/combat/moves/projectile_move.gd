class_name ProjectileMove
extends MoveBehaviour
## Generic ranged move: fire `count` projectiles, `interval` ticks apart,
## the first on the last startup tick.
##
## params:
##   count (int, 1), interval (int, 6). Between two shots there has to be a
##     tick free of the first one's daze, so that whoever is caught by one can
##     hold up a guard against the rest.
##   last_hitstun (int): the daze from the last of them, if that is another
##   curve_degrees (float, 0): degrees a second the shot bends, steered left
##     or right by the stick at the moment of release.

func total_ticks() -> int:
	return settles_at() + data.recovery


func settles_at() -> int:
	return data.startup + (_count() - 1) * _interval() + data.active


func tracks_aim() -> bool:
	return true


func on_tick() -> void:
	var since: int = t - data.startup
	if since < 0 or since % _interval() != 0 or since / _interval() >= _count():
		return
	var curve: float = 0.0
	var bend: float = float(data.params.get("curve_degrees", 0.0))
	if bend != 0.0:
		var side: float = fighter.facing.orthogonal().dot(fighter.input.move)
		if absf(side) > 0.3:
			curve = deg_to_rad(bend) * Sim.DT * -signf(side)
	var shot: Projectile = Projectile.launch(fighter, data, fighter.pos2(), way(), curve)
	if since / _interval() < _count() - 1:
		# One mark on the floor for a whole volley: the last shot leaves it.
		shot.leave_no_mark()
	else:
		shot.hit.hitstun = int(data.params.get("last_hitstun", data.hitstun))
	released(shot)


## Which way a shot goes as it leaves the hand.
func way() -> Vector2:
	return fighter.facing


## Called for each shot as it leaves the hand.
func released(_shot: Projectile) -> void:
	pass


func phase() -> int:
	if t < data.startup:
		return 0
	return 1 if t < settles_at() else 2


func _count() -> int:
	return maxi(1, int(data.params.get("count", 1)))


func _interval() -> int:
	return maxi(1, int(data.params.get("interval", 6)))
