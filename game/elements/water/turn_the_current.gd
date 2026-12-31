extends MoveBehaviour
## Turn the Current, the Tidewright's guard. Raised just as something lands,
## it goes round and back: a shot returns at its own speed, and whoever threw
## a close blow is led past the hip and left facing the wrong way.
##
## params: beyond (float): metres behind the Tidewright they end up.
##   aside (float): metres to the side they pass.


func on_perfect_guard(hit: HitInfo) -> void:
	var w: SimWorld = fighter.world
	if hit.shot != null:
		var thrower: Fighter = w.fighter_in_slot(hit.source)
		var back: Vector2 = thrower.pos2() - fighter.pos2() if thrower != null else -hit.direction
		hit.shot.turn(fighter, back if back.length() > 0.1 else -hit.direction)
		return
	var them: Fighter = w.fighter_in_slot(hit.source)
	if them == null or them.is_knocked_out() or them.pos2().distance_to(fighter.pos2()) > float(data.reach):
		return
	var way: Vector2 = (fighter.pos2() - them.pos2()).normalized()
	var side: float = 1.0 if fighter.input.move.dot(way.orthogonal()) <= 0.0 else -1.0
	var to: Vector2 = fighter.pos2() + way * float(data.params["beyond"]) \
		+ way.orthogonal() * float(data.params["aside"]) * side
	var led: HitInfo = HitInfo.from_move(data, fighter, to - them.pos2())
	led.answer = true
	led.position = them.chest()
	led.knockback = sqrt(2.0 * Fighter.KNOCK_DECEL * to.distance_to(them.pos2()))
	them.facing = way
	them.receive_hit(led)
	w.fire_cue(&"led_past", fighter.pos, fighter.element.id, {"slot": fighter.slot, "facing": way, "side": side})
