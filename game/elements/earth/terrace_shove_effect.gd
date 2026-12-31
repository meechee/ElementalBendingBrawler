extends Node3D
## The guard wall on its way: three courses of stone sliding forward with a
## bow wave of dust, leaning into the shove. The shot it draws flies at chest
## height, so the wall hangs down from there to the floor.

var _courses: Node3D
var _seed: int = 0


func setup(def: ElementDef, data: MoveData) -> void:
	_seed = randi()
	_courses = Node3D.new()
	_courses.position.y = -Fighter.CHEST
	add_child(_courses)
	var height: float = float(data.params.get("wall_height", 1.3))
	var rows: int = 4
	var tall: float = height / rows
	for row: int in rows:
		var count: int = 2 if row % 2 == 0 else 3
		for i: int in count:
			var width: float = data.radius * 2.0 / count
			var block: Node3D = EarthFx.block(Vector3(width - 0.03, tall - 0.02, 0.3), _seed + row * 10 + i,
				0.05 * ((row + i) % 2))
			block.position = Vector3((i - (count - 1) * 0.5) * width, tall * (row + 0.5), 0.0)
			_courses.add_child(block)


func _process(_delta: float) -> void:
	# It grinds along: up and over, and down again.
	var up: float = 0.5 - 0.5 * cos(Stepped.flow(0) * PI)
	_courses.rotation.x = -0.10 - 0.06 * up
	_courses.position.y = -Fighter.CHEST + 0.05 * up
