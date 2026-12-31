extends Node3D
## A quarry pillar: squared blocks stacked in staggered courses, the way the
## Stonewrights build everything. Used for the pillars of Quarry Day, both
## the ones that stay as cover and the ones that only rise and sink.

var _born: int = -1
var _sink_after: int = -1
var _height: float = 1.6
var _body: Node3D
var _element: ElementDef
var _seed: int = 0
var _shown: int = -99


func setup(def: ElementDef, _data: MoveData) -> void:
	_element = def
	_seed = randi()
	_stack(_height)


## Come up out of the floor over three drawings. With `stay_drawings`, sink
## again afterwards and free the node.
func rise(height: float = 1.6, stay_drawings: int = -1) -> void:
	if not is_equal_approx(height, _height):
		_height = height
		_stack(height)
	_born = Stepped.drawing()
	_sink_after = stay_drawings
	_step()


func _stack(height: float) -> void:
	if _body != null:
		_body.free()
	_body = Node3D.new()
	add_child(_body)
	var courses: int = maxi(2, roundi(height / 0.5))
	var each: float = height / courses
	for i: int in courses:
		var wide: float = 0.92 - 0.07 * i
		var block: Node3D = EarthFx.block(Vector3(wide, each - 0.02, wide * (0.9 if i % 2 == 0 else 1.0)), _seed + i, _element, 0.05 * (i % 2))
		block.position = Vector3((DrawnFx.rnd(_seed, i) - 0.5) * 0.10, each * (i + 0.5), (DrawnFx.rnd(_seed, i + 7) - 0.5) * 0.10)
		block.rotation.y = (DrawnFx.rnd(_seed, i + 3) - 0.5) * 0.5 + (0.4 if i % 2 == 1 else 0.0)
		_body.add_child(block)


func _process(_delta: float) -> void:
	if _born >= 0:
		_step()


func _step() -> void:
	var d: int = Stepped.drawing()
	if d == _shown:
		return
	_shown = d
	var age: int = d - _born
	if age < 0:
		return
	# Up fast, overshoot, settle.
	_body.position.y = _height * [-0.85, 0.10, -0.03, 0.0][mini(age, 3)]
	_body.rotation.z = [0.10, -0.04, 0.02, 0.0][mini(age, 3)]
	if _sink_after >= 0 and age >= _sink_after:
		var gone: int = age - _sink_after
		if gone >= 3:
			queue_free()
			return
		_body.position.y = _height * [-0.25, -0.6, -0.95][gone]
	elif _sink_after < 0 and age >= 3:
		_born = -1
