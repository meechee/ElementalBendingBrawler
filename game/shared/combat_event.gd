class_name CombatEvent
extends RefCounted
## Something that happened in the simulation that other lanes care about:
## HUD, effects, sound, bots, network (sent as guaranteed messages) and tests.

enum Type {
	MOVE_STARTED,
	HIT,
	GUARD,
	GUARD_BREAK,
	KNOCKOUT,
	COVER_CHANGED,
	ROUND_STARTED,
	ROUND_OVER,
	MATCH_OVER,
	PERFECT_GUARD,
}

var type: Type = Type.HIT
var tick: int = 0
## Slot of the fighter who caused it, or -1.
var source: int = -1
## Slot of the fighter it happened to, or -1.
var target: int = -1
var move_id: StringName = &""
var element_id: StringName = &""
var amount: float = 0.0
var position: Vector3 = Vector3.ZERO
var data: Dictionary = {}


func describe() -> String:
	return "[%d] %s src=%d tgt=%d %s %.1f" % [tick, Type.keys()[type], source, target, move_id, amount]
