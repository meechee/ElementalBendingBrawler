extends Links
## Flow, the Tidewright's way: they never come to a stop. Once the blow of a
## move is done a different move may begin at once, whether or not it hit
## anybody. The same move again waits, so whoever varies is quicker than
## whoever repeats.


func opens_at(move: MoveBehaviour, next: StringName) -> int:
	if move.data.slot == Sim.SLOT_SIGNATURE or next in [WALK, Sim.SLOT_GUARD]:
		return super(move, next)
	if next == Sim.SLOT_MOBILITY and move.fighter.landed:
		return move.data.startup
	if next != move.data.slot:
		return move.settles_at()
	return move.settles_at() + LEAST if leads_to(move, next) else move.total_ticks()


func leads_to(move: MoveBehaviour, next: StringName) -> bool:
	return next != move.data.slot or super(move, next)


func flows_from_a_miss() -> bool:
	return true
