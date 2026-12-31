extends Links
## Turn, the Galewright's way: never where the answer goes. A Circle Slip
## starts from the recovery of anything, whether or not it hit, so a miss
## costs them little. One attack leads into another only when it landed; the
## third palm landing starts the Mill Turn already part way round.

## Ticks of the Mill Turn's wind-up that the third palm has done for it.
const WOUND_UP: int = 5


func opens_at(move: MoveBehaviour, next: StringName) -> int:
	if move.data.slot == Sim.SLOT_SIGNATURE or next in [WALK, Sim.SLOT_GUARD]:
		return super(move, next)
	if next == Sim.SLOT_MOBILITY:
		return move.data.startup if move.fighter.landed else move.settles_at()
	if move.fighter.landed:
		return super(move, next)
	# The last tick, not the end: a button held down goes on with the string.
	return move.total_ticks() - 1 if next == Sim.SLOT_LIGHT and leads_to(move, next) else move.total_ticks()


func head_start(move: MoveBehaviour, next: StringName) -> int:
	return WOUND_UP if next == Sim.SLOT_HEAVY and move.data.slot == Sim.SLOT_LIGHT and move.fighter.landed \
		and move.fighter.string_step + 1 == move.blows() else 0
