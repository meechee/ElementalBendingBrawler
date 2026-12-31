extends StrikeMove
## Running Line, the Tidewright's lights: two sweeping lashes, and a third
## that wraps whoever it hits and draws them in, which sets up the push that
## follows.
##
## params: pulls (float): metres the blow draws its target in.

## It never draws them closer than this.
const NEAREST: float = 1.1


func shape_hit(hit: HitInfo, target: Fighter) -> void:
	var pull: float = float(data.params.get("pulls", 0.0))
	if pull <= 0.0:
		return
	var room: float = target.pos2().distance_to(fighter.pos2()) - NEAREST
	# The speed that is all used up over that distance.
	hit.knockback = -sqrt(2.0 * Fighter.KNOCK_DECEL * clampf(room, 0.0, pull))
