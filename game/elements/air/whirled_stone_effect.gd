extends Node3D
## A loose stone that Tower Wind picked up, flying off tumbling. It is stone,
## whoever throws it, so it is drawn as the Stonewright's is.

const TUMBLES: float = 1.1

var _stone: Node3D


func setup(_def: ElementDef, data: MoveData) -> void:
	_stone = EarthStone.body(ElementRegistry.get_element(&"earth"), data.radius, 7, Vector3(1, 0.85, 1), 0.3)
	add_child(_stone)


func _process(_delta: float) -> void:
	_stone.rotation = Vector3(-1, 0, 0.35) * Stepped.picture() * TUMBLES
