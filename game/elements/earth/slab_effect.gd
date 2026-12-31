extends Node3D
## The slab thrown up by Heave the Lintel: wider than it is tall, flat-topped,
## straight-edged. It stands as low cover, so it is drawn like cover: flat
## colour with a line.

var _born: int = -1
var _body: Node3D


func setup(def: ElementDef, data: MoveData) -> void:
	_body = Node3D.new()
	add_child(_body)
	var seed_value: int = randi()
	var squash := Vector3(1.0, 0.62, 0.72)
	var size: float = data.radius * 1.2
	_body.add_child(EarthStone.body(def, size, seed_value, squash, 0.22))
	_body.position.y = float(data.params.get("slab_height", 1.1)) * 0.5


## Play the eruption: three drawings from under the floor to standing.
func rise() -> void:
	_born = Stepped.drawing()
	_step(0)


func _process(_delta: float) -> void:
	if _born >= 0:
		_step(Stepped.drawing() - _born)


func _step(age: int) -> void:
	var rest: float = _body.get_meta(&"rest", _body.position.y)
	_body.set_meta(&"rest", rest)
	_body.position.y = rest + [-0.9, 0.3, -0.06, 0.0][mini(age, 3)]
	_body.rotation.z = [0.2, -0.08, 0.03, 0.0][mini(age, 3)]
	if age >= 3:
		_born = -1
