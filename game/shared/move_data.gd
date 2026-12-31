class_name MoveData
extends Resource
## One move as data: timing, damage, reach, cost and cues. Every move is one
## of these files plus (optionally) one behaviour script, so two moves never
## touch the same file. Times are in ticks at 60 a second; keep startups on
## multiples of 5 so hits land on a new drawing.

@export var id: StringName
@export var display_name: String = ""
## One of Sim.SLOTS.
@export var slot: StringName = &"light"
## Script extending MoveBehaviour. Null means the generic behaviour for the slot.
@export var behaviour: Script

@export_group("Timing (ticks)")
@export var startup: int = 10
@export var active: int = 3
@export var recovery: int = 12
@export var cooldown: int = 0

@export_group("Hit")
@export var damage: float = 0.0
## Speed in metres a second given to the target.
@export var knockback: float = 6.0
## Upward speed given to the target.
@export var lift: float = 0.0
@export var hitstun: int = 14
@export var hit_pause: int = 4
@export var breaks_guard: bool = false
## Until the blow has gone out, a hit of this much damage or less hurts but
## does not stop the move. 0: anything stops it.
@export var stands: float = 0.0

@export_group("Shape")
## Melee reach, or the distance a projectile travels before it fades.
@export var reach: float = 2.0
@export var arc_degrees: float = 100.0
@export var radius: float = 0.3
@export var speed: float = 20.0

@export_group("Flow")
## The second and later blows of a string. Each is a set of changes to this
## file, property name -> new value; "params" is merged into the old ones.
## The blow after the last is the first one again.
@export var string: Array[Dictionary] = []
## How many metres a strike steps, at most, to bring someone who is just out
## of reach into it.
@export var closes: float = 0.0
## For a dodge: nothing hits from the first of these ticks up to the second.
@export var slips: Vector2i = Vector2i.ZERO

@export_group("Cost and feel")
@export var breath_cost: float = 0.0
## Focus the move spends. A signature costs the whole bar (100).
@export var focus_cost: float = 0.0
## Walk speed multiplier while the move runs.
@export var move_scale: float = 0.25
## Pose family the character rig plays. See FighterVisual.
@export var pose: StringName = &"strike"
## Script extending Node3D that draws the move's effect (projectile body etc).
@export var effect: Script
## Free-form extras for the behaviour script.
@export var params: Dictionary = {}


func total_ticks() -> int:
	return startup + active + recovery


## This move with `changes` made to it, for a later blow of its string.
func changed(changes: Dictionary) -> MoveData:
	var out: MoveData = duplicate()
	for key: String in changes:
		if key == "params":
			out.params = params.duplicate()
			out.params.merge(changes[key], true)
		else:
			out.set(key, changes[key])
	return out
