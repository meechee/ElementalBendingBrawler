class_name DuelTally
extends RefCounted
## What each side did over a whole match, for the result screen.

var damage: Array[float] = [0.0, 0.0]
var best_blow: Array[float] = [0.0, 0.0]
var perfect: Array[int] = [0, 0]
## How often each side threw the other into something hard.
var slammed: Array[int] = [0, 0]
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
				if e.move_id == &"slam":
					slammed[e.source] += 1
				elif e.type != CombatEvent.Type.GUARD:
					landed[e.source] += 1
		CombatEvent.Type.PERFECT_GUARD:
			if e.target in [0, 1]:
				perfect[e.target] += 1
		CombatEvent.Type.COVER_CHANGED:
			if e.source in [0, 1] and int(e.data.get("state", 0)) == Cover.State.RUBBLE:
				stones_broken[e.source] += 1


## [what, this fighter, the other one] rows.
func rows(slot: int = 0) -> Array[PackedStringArray]:
	var a: int = slot
	var b: int = 1 - slot
	return [
		PackedStringArray(["Damage dealt", "%d" % roundi(damage[a]), "%d" % roundi(damage[b])]),
		PackedStringArray(["Hardest blow", "%d" % roundi(best_blow[a]), "%d" % roundi(best_blow[b])]),
		PackedStringArray(["Perfect guards", "%d" % perfect[a], "%d" % perfect[b]]),
		PackedStringArray(["Thrown into stone", "%d" % slammed[a], "%d" % slammed[b]]),
		PackedStringArray(["Stones sent or broken", "%d" % stones_broken[a], "%d" % stones_broken[b]]),
	]
