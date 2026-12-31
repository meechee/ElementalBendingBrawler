class_name BrazierFlame
extends Node3D
## A fire bowl's fire: a drawn flame with a smaller one in front of it, a few
## embers and a wisp of smoke, and the warm pool it lights on the floor. It
## leaps when the fight gives the crowd a reason to (see ArenaLife).

## How far the pool of light reaches, in metres.
const LIGHT_RANGE: float = 9.5
## How wide the glowing air round it is, in metres, and how strong.
const HALO: float = 7.1
const GLOW: float = 0.34

var _light: OmniLight3D
var _cards: Array[ShaderMaterial] = []


func _ready() -> void:
	add_to_group(&"arena_flames")
	for i: int in 2:
		var card := QuadMesh.new()
		card.size = Vector2(1.95, 2.3) if i == 0 else Vector2(1.45, 1.35)
		card.center_offset = Vector3(0.0 if i == 0 else 0.16, card.size.y * 0.5 - 0.06, 0.0 if i == 0 else 0.16)
		var mi := MeshInstance3D.new()
		mi.name = "Flame%d" % i
		mi.mesh = card
		var paint: ShaderMaterial = ArenaPaint.make(ArenaPaint.FLAME, {"opens": 1.0, "seed": i * 3.7 + fposmod(global_position.x * 1.7 + global_position.z, 9.0)})
		paint.render_priority = i
		mi.material_override = paint
		_cards.append(paint)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.extra_cull_margin = 1.5
		add_child(mi)
	var halo := MeshInstance3D.new()
	halo.name = "Glow"
	var round_ := QuadMesh.new()
	round_.size = Vector2.ONE * HALO
	halo.mesh = round_
	halo.position.y = 0.55
	var air: ShaderMaterial = ArenaPaint.make(ArenaPaint.GLOW, {"opens": 1.0, "seed": global_position.x + global_position.z * 0.7, "strength": GLOW})
	air.render_priority = -1
	halo.material_override = air
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_cards.append(air)
	add_child(halo)
	var spots: Array[Transform3D] = []
	for i: int in 12:
		spots.append(Transform3D(Basis.IDENTITY, Vector3(sin(i * 2.4) * 0.3, 0.8, cos(i * 2.4) * 0.3)))
	add_child(ArenaDressing.cards("Embers", 3, spots, 0.018, 0.042,
		{"tone_a": Color("ffe9a0"), "tone_b": Color("ff8a2e"), "opens": 1.0}, 12))
	_light = OmniLight3D.new()
	_light.light_color = Color(1.0, 0.56, 0.22)
	_light.light_energy = 4.0
	_light.omni_range = LIGHT_RANGE
	_light.position.y = 0.55
	add_child(_light)


## 0 is a quiet round, 1 a knockout.
func flare(amount: float) -> void:
	for paint: ShaderMaterial in _cards:
		paint.set_shader_parameter(&"flare", amount)
	_light.light_energy = 4.0 * (1.0 + amount * 0.6)
