extends Links
## Press, the Emberwright's way: a clean hit buys the next move, and nothing
## else does. After a miss, or a blow met by a guard, the whole recovery
## plays. The punches lead into each other, the kick at the end of them into
## anything bigger, and whatever landed into a jump at the target.

## How much of the stick has to point at them for a jump to count as forward.
const FORWARD: float = 0.25


func opens_at(move: MoveBehaviour, next: StringName) -> int:
	if move.data.slot == Sim.SLOT_SIGNATURE or not move.fighter.clean:
		return move.total_ticks()
	if next == Sim.SLOT_MOBILITY:
		return move.data.startup + LEAST if _onward(move.fighter) else move.total_ticks()
	return super(move, next)


func leads_to(move: MoveBehaviour, next: StringName) -> bool:
	if not move.fighter.clean:
		return false
	if next == Sim.SLOT_HEAVY and move.data.slot == Sim.SLOT_LIGHT:
		return move.fighter.string_step + 1 == move.blows()
	return super(move, next)


## The stick is pushed the way they face, or not at all.
func _onward(f: Fighter) -> bool:
	return f.input.move.length() < 0.2 or f.input.move.normalized().dot(f.facing) >= FORWARD
