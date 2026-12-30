extends Node3D
## The Stonewright's rock: chunky facets, straight edges. Used both for the
## raised rock (as cover) and for the thrown one.

var _born: int = -1
var _rising: bool = false
var _body: Node3D


func setup(def: ElementDef, data: MoveData) -> void:
	_body = Node3D.new()
	add_child(_body)
	var seed_value: int = randi()
	var mi := MeshInstance3D.new()
	mi.mesh = Shapes.rock(data.radius * 1.15, seed_value, Vector3(1, 1.15, 1), 0.3)
	mi.material_override = Toon.material(def.main.lerp(Color(0.62, 0.55, 0.47), 0.55),
		def.shadow.lerp(Color(0.35, 0.3, 0.38), 0.4), 0.0)
	_body.add_child(mi)
	_body.add_child(Shapes.hull_instance(
		Shapes.rock_hull(data.radius * 1.15, seed_value, Vector3(1, 1.15, 1), 0.3),
		Toon.line_of(def.shadow)))


## Play the pop-up: three drawings from under the floor to standing.
func rise() -> void:
	_rising = true
	_born = Stepped.drawing()
	_body.position.y = -0.8


func _process(_delta: float) -> void:
	if _rising:
		var age: int = Stepped.drawing() - _born
		_body.position.y = [-0.5, 0.95, 0.72, 0.75][mini(age, 3)]
		if age >= 3:
			_rising = false
	elif _born < 0:
		# Thrown: tumble on the drawing clock.
		_body.rotation = Vector3(Stepped.drawing() * 0.9, Stepped.drawing() * 0.37, 0)
