extends MoveBehaviour
## Weathervane, the Galewright's guard: nothing is stopped, it is shown past.
## A shot met by an ordinary guard flies on aside; met just in time it goes
## off a quarter circle. A close blow met just in time finds nobody there:
## the Galewright is already behind whoever threw it.
##
## params:
##   aside_degrees (float): how far an ordinary guard turns a shot
##   behind (float): metres behind them, and round_ticks (int) to get there

const QUARTER: float = PI * 0.5


func on_guard(hit: HitInfo) -> void:
	if hit.shot != null:
		hit.shot.turn(fighter, hit.direction.rotated(deg_to_rad(float(data.params["aside_degrees"])) * _side(hit)))


func on_perfect_guard(hit: HitInfo) -> void:
	if hit.shot != null:
		hit.shot.turn(fighter, hit.direction.rotated(QUARTER * _side(hit)))
		return
	var w: SimWorld = fighter.world
	var them: Fighter = w.fighter_in_slot(hit.source)
	if them == null or them.is_knocked_out() or them.pos2().distance_to(fighter.pos2()) > data.reach:
		return
	var side: float = _side(hit)
	w.fire_cue(&"slips_behind", fighter.pos, fighter.element.id, {"slot": fighter.slot, "facing": fighter.facing, "side": side})
	fighter.go_round(them, PI * side, int(data.params["round_ticks"]), float(data.params["behind"]))
	var lost: HitInfo = HitInfo.from_move(data, fighter, hit.direction)
	lost.answer = true
	lost.position = them.chest()
	them.receive_hit(lost)


## Which way round: with the stick, or past the lead shoulder.
func _side(hit: HitInfo) -> float:
	var lean: float = hit.direction.orthogonal().dot(fighter.input.move)
	return -signf(lean) if absf(lean) > 0.3 else 1.0
