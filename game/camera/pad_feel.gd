class_name PadFeel
extends Node
## What a blow is in the hands: the gamepad's two motors, for one player at
## this machine. The big slow motor is weight coming in, the small quick one
## is the player's own blow landing. Only what happens to or because of this
## fighter is felt, so a held pad is never noise.

## Which motor, how hard (0 to 1) and for how long (seconds).
## x is the small quick motor, y the big slow one.
const GUARDED := Vector3(0.30, 0.10, 0.08)
const PERFECT := Vector3(1.00, 0.25, 0.14)
const BROKEN := Vector3(0.60, 1.00, 0.34)
const SLAMMED := Vector3(0.40, 1.00, 0.30)
const FLOORED := Vector3(0.10, 0.70, 0.20)
const FINISHED := Vector3(0.80, 1.00, 0.55)
const REFUSED := Vector3(0.22, 0.00, 0.05)
const SIGNATURE := Vector3(0.35, 0.70, 0.30)

var world: SimWorld
var slot: int = -1
var pad: int = 0
## What is running now, and how much of it is left.
var _now: Vector3 = Vector3.ZERO
## How the motors are reached. Tests put their own here.
var motors: Callable = Input.start_joy_vibration


static func for_player(fighter: Fighter, device: int) -> PadFeel:
	var feel := PadFeel.new()
	feel.name = "PadFeel"
	feel.world = fighter.world
	feel.slot = fighter.slot
	feel.pad = device
	return feel


func _ready() -> void:
	world.combat_event.connect(_on_event)
	world.cue.connect(_on_cue)


func _process(delta: float) -> void:
	_now.z = maxf(0.0, _now.z - delta)


func _exit_tree() -> void:
	if _now.z > 0.0:
		Input.stop_joy_vibration(pad)


## Landing a blow: a tap that grows with it.
static func dealt(damage: float) -> Vector3:
	var hard: float = clampf(damage / 26.0, 0.0, 1.0)
	return Vector3(lerpf(0.28, 0.85, hard), lerpf(0.0, 0.55, hard), lerpf(0.06, 0.20, hard))


## Taking one: lower, longer and harder than giving the same.
static func taken(damage: float) -> Vector3:
	var hard: float = clampf(damage / 26.0, 0.0, 1.0)
	return Vector3(lerpf(0.15, 0.60, hard), lerpf(0.38, 1.0, hard), lerpf(0.10, 0.32, hard))


## A weaker blow never cuts a stronger one short.
func give(what: Vector3) -> void:
	var much: float = PlayerSettings.value(&"rumble")
	if much <= 0.0 or (_now.z > 0.0 and maxf(what.x, what.y) < maxf(_now.x, _now.y)):
		return
	_now = what
	motors.call(pad, what.x * much, what.y * much, what.z)


func _on_event(e: CombatEvent) -> void:
	var mine: bool = e.source == slot
	var on_me: bool = e.target == slot
	if not mine and not on_me:
		return
	match e.type:
		CombatEvent.Type.HIT:
			if e.amount > 0.0:
				give(taken(e.amount) if on_me else dealt(e.amount))
		CombatEvent.Type.GUARD:
			give(GUARDED)
		CombatEvent.Type.PERFECT_GUARD:
			give(PERFECT)
		CombatEvent.Type.GUARD_BREAK:
			give(BROKEN)
		CombatEvent.Type.KNOCKOUT:
			give(FINISHED)
		CombatEvent.Type.MOVE_STARTED:
			if mine and world.fighter_in_slot(slot).current_slot == Sim.SLOT_SIGNATURE:
				give(SIGNATURE)


func _on_cue(cue_name: StringName, _at: Vector3, _element: StringName, data: Dictionary) -> void:
	if int(data.get("slot", -1)) != slot:
		return
	match cue_name:
		&"slam":
			give(SLAMMED)
		&"land":
			if float(data.get("speed", 0.0)) >= Fighter.HARD_LANDING:
				give(FLOORED)
		&"no_breath", &"no_focus":
			give(REFUSED)
