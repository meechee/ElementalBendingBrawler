extends Node3D
## The Stonewright's rock: chunky facets, straight edges. Used both for the
## raised rock (as cover) and for the thrown one.

var _born: int = -1
var _rising: bool = false
var _body: Node3D


func setup(def: ElementDef, data: MoveData) -> void:
	_body = Node3D.new()
	add_child(_body)
	_body.add_child(EarthStone.body(def, data.radius * 1.15, randi(), Vector3(1, 1.15, 1), 0.3))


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
