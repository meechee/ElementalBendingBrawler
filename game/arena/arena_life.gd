class_name ArenaLife
extends Node
## The arena answering the fight: the crowd rises for a good hit and roars
## for a knockout, and feet in the channel leave rings on the water. It only
## listens; nothing here reaches the simulation.

const RIPPLES: int = 12
const RIPPLE_DRAWINGS: int = 9
## Damage that brings the whole crowd to its feet.
const BIG_HIT: float = 28.0

var world: SimWorld
var cheer: float = 0.0

var _crowd: ShaderMaterial
var _water: ShaderMaterial
var _last: int = -1
var _rings := PackedVector4Array()
var _next: int = 0
var _born := PackedInt32Array()
var _before: Dictionary[int, Vector2] = {}


func attach(sim_world: SimWorld, arena: Node3D) -> void:
	world = sim_world
	_rings.resize(RIPPLES)
	_born.resize(RIPPLES)
	_born.fill(-1000)
	for n: Node in arena.get_children():
		if n.name == &"Crowd0":
			_crowd = (n as GeometryInstance3D).material_override
		elif n.name == &"Channel":
			_water = (n as GeometryInstance3D).material_override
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
	var d: int = Stepped.drawing()
	if d == _last:
		return
	_last = d
	if _crowd != null:
		_crowd.set_shader_parameter(&"cheer", cheer)
	if _water != null and world != null:
		_ripple(d)


func _ripple(d: int) -> void:
	for f: Fighter in world.fighters:
		var p: Vector2 = f.pos2()
		var r: float = p.length()
		if r > ArenaDressing.CHANNEL_INNER - 0.1 and r < ArenaDressing.CHANNEL_OUTER + 0.1 and f.pos.y < 0.2 \
				and (d % 7 == 0 or p.distance_to(_before.get(f.slot, p + Vector2.ONE * 9.0)) > 0.55):
			_before[f.slot] = p
			_rings[_next] = Vector4(p.x, p.y, 0.0, 0.85)
			_born[_next] = d
			_next = (_next + 1) % RIPPLES
	for i: int in RIPPLES:
		var age: float = float(d - _born[i]) / RIPPLE_DRAWINGS
		_rings[i].z = clampf(age, 0.0, 1.0)
		if age > 1.0:
			_rings[i].w = 0.0
	_water.set_shader_parameter(&"ripples", _rings)
