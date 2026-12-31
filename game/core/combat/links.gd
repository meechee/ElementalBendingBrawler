class_name Links
extends RefCounted
## How one trade's moves join up: when the next thing a player asks for may
## cut the move in progress short. This is the Stonewright's way, and the way
## of any trade without one of its own (ElementDef.links). It keeps no state.
##
## A light leads into another light until its string is done, and into
## anything bigger; a heavy into the special or the signature. A dodge gets
## out of anything that landed, and out of most of a miss. Nothing cuts in
## before the move's own blow is struck.

## Walking off out of a move, as a thing to do next.
const WALK: StringName = &"walk"
## How much of a move's recovery has to be served before something else may
## cut in, when the move hit nobody. A blow that landed opens far sooner.
const DODGE_AFTER: float = 0.35
const LINK_AFTER: float = 0.6
const GUARD_AFTER: float = 0.6
const WALK_AFTER: float = 0.5
## Ticks of recovery every link takes, so that each blow is still seen.
const LEAST: int = 3


## The tick from which `next` (a slot, or WALK) may cut `move` short.
func opens_at(move: MoveBehaviour, next: StringName) -> int:
	var whole: int = move.total_ticks()
	if move.data.slot == Sim.SLOT_SIGNATURE:
		return whole
	var from: int = move.settles_at()
	var rest: int = whole - from
	match next:
		WALK:
			return from + ceili(rest * WALK_AFTER)
		Sim.SLOT_GUARD:
			return from + ceili(rest * GUARD_AFTER)
		Sim.SLOT_MOBILITY:
			return move.data.startup if move.fighter.landed else from + ceili(rest * DODGE_AFTER)
	if not leads_to(move, next):
		return whole
	return from + (mini(LEAST, rest) if move.fighter.landed else ceili(rest * LINK_AFTER))


## Whether `next` can follow before `move` is quite over.
func leads_to(move: MoveBehaviour, next: StringName) -> bool:
	if move.data.slot == Sim.SLOT_LIGHT and next == Sim.SLOT_LIGHT:
		return move.fighter.string_step + 1 < move.blows()
	return move.data.slot != Sim.SLOT_MOBILITY and Sim.STRENGTH.find(next) > Sim.STRENGTH.find(move.data.slot)


## How many ticks of its wind-up `next` has behind it already when it comes
## straight out of `move`.
func head_start(_move: MoveBehaviour, _next: StringName) -> int:
	return 0


## Whether anything can follow a blow that hit nobody. For bots.
func flows_from_a_miss() -> bool:
	return false
