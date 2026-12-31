class_name Sim
extends RefCounted
## Constants every lane shares. The simulation advances in whole ticks and
## never reads wall-clock time, so the same inputs give the same result.

const TICK_RATE: int = 60
const DT: float = 1.0 / 60.0
## A drawing of an effect, in ticks: effects are timed in twelve a second and
## shown at twenty (see Stepped). Fighters hold nothing, they move smoothly.
const POSE_TICKS: int = 5

const SLOT_LIGHT: StringName = &"light"
const SLOT_HEAVY: StringName = &"heavy"
const SLOT_RANGED: StringName = &"ranged"
const SLOT_GUARD: StringName = &"guard"
const SLOT_MOBILITY: StringName = &"mobility"
const SLOT_SIGNATURE: StringName = &"signature"
## Order matters: it is the wire order of slots and the priority when two
## buttons go down on the same tick (later in this list wins).
const SLOTS: Array[StringName] = [
	SLOT_LIGHT, SLOT_HEAVY, SLOT_RANGED, SLOT_GUARD, SLOT_MOBILITY, SLOT_SIGNATURE,
]

## Attacks from weakest to strongest: each may follow straight on from any
## before it.
const STRENGTH: Array[StringName] = [SLOT_LIGHT, SLOT_HEAVY, SLOT_RANGED, SLOT_SIGNATURE]

const MIN_COMBATANTS: int = 2
const MAX_COMBATANTS: int = 6


static func ticks(seconds: float) -> int:
	return roundi(seconds * TICK_RATE)


static func seconds(tick_count: int) -> float:
	return float(tick_count) / TICK_RATE


static func slot_index(slot: StringName) -> int:
	return SLOTS.find(slot)
