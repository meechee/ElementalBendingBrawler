class_name ArenaLife
extends Node
## The arena answering the fight: the crowd jumps up for a good hit and roars
## for a knockout, and the fire bowls leap with it. It only listens; nothing
## here reaches the simulation.

## Damage that brings the whole crowd to its feet.
const BIG_HIT: float = 28.0
## How quickly the stands take up a cheer: this many times over in a second.
const GETS_UP: float = 11.0

var world: SimWorld
var cheer: float = 0.0

var _crowd: ShaderMaterial
var _flames: Array[BrazierFlame] = []
var _shown: float = 0.0


func attach(sim_world: SimWorld, arena: Node3D) -> void:
	world = sim_world
	var crowd := arena.get_node_or_null(^"Crowd") as GeometryInstance3D
	if crowd != null:
		_crowd = crowd.material_override
	for from: Node in [arena, sim_world]:
		for n: Node in from.find_children("*", "Node3D", true, false):
			if n is BrazierFlame:
				_flames.append(n)
	world.combat_event.connect(_on_event)


func _on_event(e: CombatEvent) -> void:
	match e.type:
		CombatEvent.Type.HIT:
			cheer = maxf(cheer, clampf(e.amount / BIG_HIT, 0.15, 0.85))
		CombatEvent.Type.KNOCKOUT, CombatEvent.Type.ROUND_OVER, CombatEvent.Type.MATCH_OVER:
			cheer = 1.0


func _process(delta: float) -> void:
	# A roar holds for a moment, then the stands settle over a few seconds.
	cheer = move_toward(cheer, 0.0, delta * 0.35)
	if is_equal_approx(cheer, _shown):
		return
	# They need a moment to get up.
	_shown = lerpf(_shown, cheer, 1.0 - exp(-GETS_UP * delta)) if absf(cheer - _shown) > 0.002 else cheer
	if _crowd != null:
		_crowd.set_shader_parameter(&"cheer", _shown)
	# Fire is a mark of danger elsewhere, so only a real moment lifts it.
	var leap: float = smoothstep(0.45, 1.0, _shown)
	for f: BrazierFlame in _flames:
		if is_instance_valid(f):
			f.flare(leap)
