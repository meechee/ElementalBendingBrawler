extends Node3D
## Heave the Lintel: two squared blocks with a long lintel stone across them,
## ripped out of the floor in one piece. It stands as low cover, so it is
## built the way the Stonewrights build everything: in staggered courses.

var _born: int = -1
var _body: Node3D
var _chips: Node3D
var _height: float = 1.1
var _def: ElementDef


func setup(def: ElementDef, data: MoveData) -> void:
	_def = def
	_height = float(data.params.get("slab_height", 1.3))
	var wide: float = float(data.params.get("slab_width", data.radius * 2.0))
	var deep: float = float(data.params.get("slab_depth", 0.6))
	var seed_value: int = randi()
	_body = Node3D.new()
	add_child(_body)
	# Two squared blocks shoulder to shoulder and the long lintel over both.
	var low: float = _height * 0.47
	for side: float in [-1.0, 1.0]:
		var foot: Node3D = EarthFx.block(Vector3(wide * 0.49, low + 0.30, deep * 0.96), seed_value + int(side) + 5, 0.06)
		foot.position = Vector3(side * wide * 0.25, (low - 0.30) * 0.5, 0.0)
		_body.add_child(foot)
	var lintel: Node3D = EarthFx.block(Vector3(wide * 1.04, _height - low, deep * 1.06), seed_value)
	lintel.position = Vector3(0.0, low + (_height - low) * 0.5, 0.0)
	lintel.rotation.y = 0.04
	_body.add_child(lintel)
	_chips = EarthFx.chips(8, wide * 0.60, 0.075, seed_value, EarthFx.floor_under(self))
	add_child(_chips)


func _ready() -> void:
	StoneWear.watch(self, _body, _height * 0.7, _def)
	if _born >= 0:
		MoveFx.leave(FxCrack.make(1.45, 17 + randi() % 997, _def), self)
		MoveFx.leave(FxDust.make(1.35, randi() % 997), self)


## Play the eruption: three drawings from under the floor to standing.
func rise() -> void:
	_born = Stepped.tick()
	_step(0)


func _process(_delta: float) -> void:
	if _born >= 0:
		_step(Stepped.age(_born))


func _step(age: float) -> void:
	_body.position.y = _height * Stepped.along([-0.8, 0.26, -0.05, 0.0], age)
	_body.rotation.z = Stepped.along([0.2, -0.08, 0.03, 0.0], age)
	_body.rotation.x = Stepped.along([-0.25, 0.1, -0.03, 0.0], age)
	_chips.position.y = Stepped.along([0.0, 0.3, 0.06, 0.0], age)
	_chips.scale = Vector3.ONE * Stepped.along([0.5, 1.2, 1.0, 1.0], age)
	if age >= 3:
		_born = -1
