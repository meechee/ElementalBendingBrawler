class_name VfxDirector
extends Node3D
## Listens to the simulation's events and cues and draws the reactions:
## impact stars, dust rings, camera shake. The simulation never waits on or
## knows about any of this, so it can be swapped or switched off freely.
## The effects lane owns this file from here on.

var world: SimWorld
var camera: Camera3D


func attach(sim_world: SimWorld, view: Camera3D) -> void:
	world = sim_world
	camera = view
	world.combat_event.connect(_on_event)
	world.cue.connect(_on_cue)


func _on_event(e: CombatEvent) -> void:
	var def: ElementDef = ElementRegistry.get_element(e.element_id)
	var first: Color = def.accent if def != null else Color(1.0, 0.95, 0.8)
	var second: Color = def.main if def != null else Color(0.9, 0.8, 0.6)
	match e.type:
		CombatEvent.Type.HIT:
			add_child(ImpactBurst.make(e.position, 0.7 + e.amount * 0.045, first, second))
			_shake(0.05 + e.amount * 0.012)
		CombatEvent.Type.GUARD:
			add_child(ImpactBurst.make(e.position, 0.6, Color(0.9, 0.95, 1.0), Color(0.7, 0.8, 0.95), 4))
		CombatEvent.Type.GUARD_BREAK:
			add_child(ImpactBurst.make(e.position, 1.5, first, Color.WHITE, 9))
			_shake(0.3)
		CombatEvent.Type.KNOCKOUT:
			add_child(ImpactBurst.make(e.position + Vector3(0, 1.2, 0), 2.2, first, second, 11))
			add_child(DustRing.make(e.position, 2.4, Color(0.95, 0.9, 0.8)))
			_shake(0.5)


func _on_cue(cue_name: StringName, at: Vector3, element_id: StringName, _data: Dictionary) -> void:
	var def: ElementDef = ElementRegistry.get_element(element_id)
	match cue_name:
		&"stomp":
			add_child(DustRing.make(at, 1.6, Color(0.6, 0.52, 0.44)))
			_shake(0.12)
		&"rock_raised":
			add_child(DustRing.make(at, 1.0, Color(0.9, 0.85, 0.72)))
		&"impact_cover":
			add_child(ImpactBurst.make(at, 0.55, Color(0.95, 0.92, 0.85),
				def.main if def != null else Color.GRAY, 5))
		&"cover_cracked":
			add_child(DustRing.make(at, 1.4, Color(0.85, 0.8, 0.7)))
		&"cover_rubble":
			add_child(DustRing.make(at, 2.0, Color(0.85, 0.8, 0.7)))
			add_child(ImpactBurst.make(at + Vector3(0, 0.8, 0), 1.3, Color(0.95, 0.9, 0.8), Color(0.7, 0.65, 0.58), 6))
			_shake(0.18)


func _shake(amount: float) -> void:
	if camera != null and is_instance_valid(camera) and camera.has_method(&"add_shake"):
		camera.call(&"add_shake", amount)
