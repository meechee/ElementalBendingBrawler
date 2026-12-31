class_name DuelTally
extends RefCounted
## What each side did over a whole match, for the result screen.

var damage: Array[float] = [0.0, 0.0]
var best_blow: Array[float] = [0.0, 0.0]
var perfect: Array[int] = [0, 0]
var stones_broken: Array[int] = [0, 0]
var started: Array[int] = [0, 0]
var landed: Array[int] = [0, 0]


func watch(world: SimWorld) -> void:
	world.combat_event.connect(_on_event)


func _on_event(e: CombatEvent) -> void:
	match e.type:
		CombatEvent.Type.MOVE_STARTED:
			if e.source in [0, 1]:
				started[e.source] += 1
		CombatEvent.Type.HIT, CombatEvent.Type.GUARD_BREAK, CombatEvent.Type.GUARD:
			if e.source in [0, 1]:
				damage[e.source] += e.amount
				best_blow[e.source] = maxf(best_blow[e.source], e.amount)
				if e.type != CombatEvent.Type.GUARD:
					landed[e.source] += 1
		CombatEvent.Type.PERFECT_GUARD:
			if e.target in [0, 1]:
				perfect[e.target] += 1
		CombatEvent.Type.COVER_CHANGED:
			if e.source in [0, 1] and int(e.data.get("state", 0)) == Cover.State.RUBBLE:
				stones_broken[e.source] += 1


## [what, left, right] rows.
func rows() -> Array[PackedStringArray]:
	return [
		PackedStringArray(["Damage dealt", "%d" % roundi(damage[0]), "%d" % roundi(damage[1])]),
		PackedStringArray(["Hardest blow", "%d" % roundi(best_blow[0]), "%d" % roundi(best_blow[1])]),
		PackedStringArray(["Blows landed", "%d" % landed[0], "%d" % landed[1]]),
		PackedStringArray(["Perfect guards", "%d" % perfect[0], "%d" % perfect[1]]),
		PackedStringArray(["Stones sent or broken", "%d" % stones_broken[0], "%d" % stones_broken[1]]),
	]
