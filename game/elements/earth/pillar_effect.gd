extends Node3D
## A quarry pillar: squared blocks in staggered courses under a rough broken
## cap, the way the Stonewrights build everything. Used for the pillars of
## Quarry Day, both the ones that stay as cover and the ones that only rise
## and sink.

var _born: int = -1
var _sink_after: int = -1
var _height: float = 1.6
var _width: float = 0.7
var _body: Node3D
var _chips: Node3D
var _element: ElementDef
var _seed: int = 0
var _shown: int = -99


func setup(def: ElementDef, data: MoveData) -> void:
	_element = def
	_seed = randi()
	_width = data.radius * 1.3


func _ready() -> void:
	if _sink_after >= 0:
		# One that is only drawn: the camera has to be told to look past it.
		add_to_group(FollowCamera.DRAWN_STONE)
		set_meta(&"height", _height)
	if _body == null:
		_stack(_height)


## Come up out of the floor over three drawings. With `stay_drawings`, sink
## again afterwards and free the node.
func rise(height: float = 1.6, stay_drawings: int = -1) -> void:
	if _body == null or not is_equal_approx(height, _height):
		_height = height
		_stack(height)
	_born = Stepped.tick()
	_sink_after = stay_drawings
	_shown = -99
	_step()


func _stack(height: float) -> void:
	if _body != null:
		_body.free()
		_chips.free()
	_body = Node3D.new()
	add_child(_body)
	var cap: float = minf(0.34, height * 0.25)
	var courses: int = maxi(2, roundi((height - cap) / 0.46))
	var each: float = (height - cap) / courses
	for i: int in courses:
		var wide: float = _width * (1.0 - 0.07 * i)
		var block: Node3D = EarthFx.block(Vector3(wide, each - 0.015, wide * (0.86 if i % 2 == 0 else 1.0)),
			_seed + i, _element, 0.05 * (i % 2), 1.0 if i % 2 == 0 else 0.0)
		block.position = Vector3((DrawnFx.rnd(_seed, i) - 0.5) * 0.07, each * (i + 0.5), (DrawnFx.rnd(_seed, i + 7) - 0.5) * 0.07)
		block.rotation.y = (DrawnFx.rnd(_seed, i + 3) - 0.5) * 0.3 + (0.22 if i % 2 == 1 else 0.0)
		_body.add_child(block)
	var top: Node3D = EarthFx.stone(_width * 0.5, _seed + 99, Vector3(1.0, 0.75, 0.95), _element, 1.0, 0.26)
	top.position = Vector3(0, height - cap * 0.62, 0)
	_body.add_child(top)
	_chips = EarthFx.chips(4, _width * 0.85, 0.07, _seed, _element, EarthFx.floor_under(self))
	add_child(_chips)


func _process(_delta: float) -> void:
	if _born >= 0:
		_step()


func _step() -> void:
	var d: int = Stepped.picture()
	if d == _shown:
		return
	_shown = d
	var age: float = Stepped.age(_born)
	if age < 0.0:
		return
	# Up fast, overshoot, settle.
	_body.position.y = _height * Stepped.along([-0.85, 0.10, -0.03, 0.0], age)
	_body.rotation.z = Stepped.along([0.10, -0.04, 0.02, 0.0], age)
	_chips.position.y = Stepped.along([0.0, 0.25, 0.05, 0.0], age)
	_chips.scale = Vector3.ONE * Stepped.along([0.5, 1.15, 1.0, 1.0], age)
	if _sink_after >= 0 and age >= _sink_after:
		var gone: float = age - _sink_after
		if gone >= 3:
			queue_free()
			return
		_body.position.y = _height * Stepped.along([-0.25, -0.6, -0.95], gone)
		_chips.visible = false
	elif _sink_after < 0 and age >= 3:
		_born = -1
