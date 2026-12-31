extends SwingEffect
## Running Line: a ribbon of water that whips out from the hand and cracks at
## its tip. Round, flowing, never a straight edge.

var _ribbon: MeshInstance3D
var _core: MeshInstance3D
var _tip: MeshInstance3D


func _build() -> void:
	drawings = 3
	_ribbon = flat_part(null, element.main, Vector3(0.22, Fighter.CHEST, -0.35))
	_core = flat_part(null, element.accent, Vector3(0.22, Fighter.CHEST + 0.01, -0.35))
	_tip = flat_part(Shapes.ring(0.1, 0.24, 10), element.accent)
	_tip.visible = false


func _show(age: float) -> void:
	var reach: float = data.reach - 0.35
	var length: float = reach * Stepped.along([0.62, 1.0, 0.9], age)
	var phase: float = Stepped.along([0.0, 1.9, 3.4], age)
	_ribbon.mesh = Shapes.ribbon(length, Stepped.along([0.36, 0.3, 0.14], age), 0.3, phase)
	_core.mesh = Shapes.ribbon(length, Stepped.along([0.13, 0.11, 0.05], age), 0.3, phase)
	# The crack: a ring that opens at the tip on the middle drawing.
	_tip.visible = age == 1
	_tip.position = Vector3(0.22 + sin(TAU * 1.25 + phase) * 0.3, Fighter.CHEST, -0.35 - length)
