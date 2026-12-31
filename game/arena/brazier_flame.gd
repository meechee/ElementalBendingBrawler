class_name BrazierFlame
extends Node3D
## A drawn flame: three pointed shapes that change on the drawing clock.

var _licks: Array[MeshInstance3D] = []
var _last: int = -1


func _ready() -> void:
	var colours: Array[Color] = [Color(1.0, 0.416, 0.239), Color(1.0, 0.62, 0.27), Color(1.0, 0.847, 0.302)]
	for i: int in 3:
		var cone := CylinderMesh.new()
		cone.top_radius = 0.0
		cone.bottom_radius = 0.62 - i * 0.17
		cone.height = 1.5 - i * 0.35
		cone.radial_segments = 6
		cone.rings = 1
		var mi := MeshInstance3D.new()
		mi.mesh = cone
		mi.material_override = Toon.flat(colours[i], false)
		mi.position.y = cone.height * 0.5
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		_licks.append(mi)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.6, 0.3)
	light.light_energy = 4.0
	# The warm ring ends about 3.5 m out, just short of the boulders, so its
	# edge never cuts across a piece of cover.
	light.omni_range = 4.5
	light.position.y = 0.8
	add_child(light)


func _process(_delta: float) -> void:
	var d: int = Stepped.drawing()
	if d == _last:
		return
	_last = d
	for i: int in _licks.size():
		var k: float = float(hash([d, i]) % 100) / 100.0
		_licks[i].scale = Vector3(0.85 + k * 0.3, 0.8 + k * 0.5, 0.85 + k * 0.3)
		_licks[i].rotation = Vector3((k - 0.5) * 0.3, d * 0.7 + i, (k - 0.5) * 0.3)
