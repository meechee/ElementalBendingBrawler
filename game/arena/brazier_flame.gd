class_name BrazierFlame
extends Node3D
## The brazier's fire: a drawn flame with a smaller one in front of it, a few
## embers, and the warm ring it lights on the floor.


func _ready() -> void:
	for i: int in 2:
		var card := QuadMesh.new()
		card.size = Vector2(2.1, 2.35) if i == 0 else Vector2(1.5, 1.35)
		card.center_offset = Vector3(0.0 if i == 0 else 0.22, card.size.y * 0.5 - 0.06, 0.0 if i == 0 else 0.16)
		var mi := MeshInstance3D.new()
		mi.name = "Flame%d" % i
		mi.mesh = card
		mi.material_override = ArenaPaint.make(ArenaPaint.FLAME, {"seed": i * 3.7})
		(mi.material_override as ShaderMaterial).render_priority = i
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.extra_cull_margin = 1.0
		add_child(mi)
	var spots: Array[Transform3D] = []
	for i: int in 9:
		spots.append(Transform3D(Basis.IDENTITY, Vector3(sin(i * 2.4) * 0.3, 0.7, cos(i * 2.4) * 0.3)))
	add_child(ArenaDressing.cards("Embers", 4, spots, 0.02, 0.045,
		{"tone_a": Color("ffd9b8"), "tone_b": Color("ff6a3d")}, 12))
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.6, 0.4)
	light.light_energy = 4.0
	# The warm ring ends about 3.5 m out, just short of the boulders, so its
	# edge never cuts across a piece of cover.
	light.omni_range = 4.5
	light.position.y = 0.55
	add_child(light)
