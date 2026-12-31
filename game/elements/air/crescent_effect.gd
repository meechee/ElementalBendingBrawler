extends Node3D
## The Galewright's bent reed: three open arcs of wind, one behind another,
## rocking as they fly. Sunny yellow and cream on a lavender edge.

const EDGE: float = 0.05

var _arcs: Array[Node3D] = []


func setup(def: ElementDef, data: MoveData) -> void:
	for i: int in 3:
		var radius: float = data.radius * (1.0 - i * 0.22)
		var thick: float = data.radius * (0.46 - i * 0.1)
		var arc := Node3D.new()
		arc.position = Vector3(0, (i - 1) * 0.12, i * 0.28)
		arc.rotation.y = PI
		add_child(arc)
		for layer: int in 2:
			var part := MeshInstance3D.new()
			part.mesh = Shapes.crescent(radius, thick + (EDGE * 2.0 if layer == 0 else 0.0), 160.0)
			var fill: Color = def.accent if i == 1 else def.main
			part.material_override = Toon.flat(def.shadow if layer == 0 else fill)
			part.position.y = layer * 0.015
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			arc.add_child(part)
		_arcs.append(arc)


func _process(_delta: float) -> void:
	for i: int in _arcs.size():
		_arcs[i].rotation.z = 0.35 * sin(Stepped.drawing() * 1.7 + i)
