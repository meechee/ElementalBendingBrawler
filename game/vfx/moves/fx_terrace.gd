class_name FxTerrace
extends Node3D
## Terrace, the Stonewright's guard: a waist-high wall of staggered stone
## courses that grows out of the floor in front of the fighter and sinks
## again when the guard drops. It is a drawing of the guard, not cover: the
## match rules decide what is blocked.

var element: ElementDef
var _born: int = 0
var _leaving: int = -1
var _wall: Node3D
var _shown: int = -99


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_born = Stepped.tick()
	_wall = Node3D.new()
	add_child(_wall)
	# Three courses, staggered like dry-stone walling, bowed around the fighter.
	for row: int in 3:
		var count: int = 3 if row % 2 == 0 else 4
		for i: int in count:
			var width: float = 1.5 / count
			var x: float = (i - (count - 1) * 0.5) * width
			var block: Node3D = EarthFx.block(Vector3(width - 0.03, 0.30, 0.26), row * 10 + i, element, 0.05 * ((row + i) % 2))
			block.position = Vector3(x, 0.16 + row * 0.31, -0.95 + x * x * 0.32)
			block.rotation.y = -x * 0.62
			_wall.add_child(block)
	_step()


func leave() -> void:
	if _leaving < 0:
		_leaving = Stepped.tick()


func _process(_delta: float) -> void:
	_step()


func _step() -> void:
	var d: int = Stepped.picture()
	if d == _shown:
		return
	_shown = d
	if _leaving >= 0:
		var gone: float = Stepped.age(_leaving)
		if gone >= 2:
			queue_free()
			return
		_wall.position.y = Stepped.along([-0.45, -0.85], gone)
		return
	_wall.position.y = Stepped.along([-0.6, 0.06, 0.0], Stepped.age(_born))
