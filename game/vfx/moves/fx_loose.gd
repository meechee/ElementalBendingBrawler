class_name FxLoose
extends DrawnFx
## Loose stones that lay round something which has gone. They lie there for a
## moment longer, and then the floor takes them back.

## Drawings it takes the last of them to sink, and how deep that is, metres.
const SINKS: float = 4.0
const DEEP: float = 0.16

var _what: Node3D


static func make(what: Node3D) -> FxLoose:
	var l := FxLoose.new()
	l._what = what
	return l


func _build() -> void:
	drawings = 14
	add_child(_what)


func _draw_age(age: float) -> void:
	position.y = -DEEP * smoothstep(drawings - SINKS, drawings, age)
