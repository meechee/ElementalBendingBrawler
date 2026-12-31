extends MoveBehaviour
## Backdraft, the Emberwright's guard. Raised just as something lands, it
## sets off a fan of heat at whoever is in front. A sent rock comes through
## more of it than anything else does.
##
## params: rock_share (float): how much of a sent rock an ordinary guard
## takes off.


func on_perfect_guard(_hit: HitInfo) -> void:
	var w: SimWorld = fighter.world
	w.fire_cue(&"backdraft", fighter.pos, fighter.element.id, {"slot": fighter.slot, "facing": fighter.facing, "data": data})
	for them: Fighter in w.enemies_of(fighter):
		var off: Vector2 = them.pos2() - fighter.pos2()
		if off.length() > data.reach + Fighter.RADIUS or absf(fighter.facing.angle_to(off)) > deg_to_rad(data.arc_degrees) * 0.5 \
				or not w.collision.segment_clear(fighter.pos2(), them.pos2(), Fighter.CHEST):
			continue
		var fan: HitInfo = HitInfo.from_move(data, fighter, off)
		fan.answer = true
		fan.position = them.chest()
		them.receive_hit(fan)


func takes_off(hit: HitInfo) -> float:
	return float(data.params["rock_share"]) if hit.shot != null and hit.shot.smashes else super(hit)
