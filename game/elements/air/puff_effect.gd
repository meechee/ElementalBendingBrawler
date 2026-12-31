extends Node3D
## Threading Palms: a thin crescent of wind off the palm, tipped a little to
## one side and then the other, with a second, smaller one riding inside it
## and a line running back from each horn.

const WIDE: float = 1.15
## Open to its full width by drawing.
const OPEN: Array[float] = [0.45, 0.85, 1.0, 1.08]

static var _tips: int = 0

var _outer: MeshInstance3D
var _inner: MeshInstance3D
var _born: int = 0
var _shown: float = -1.0


func setup(_def: ElementDef, _data: MoveData) -> void:
	_tips += 1
	var tip: float = 0.55 if _tips % 2 == 0 else -0.55
	_outer = WindFx.body(_tips * 5, 9.0, 0.34, 4.0)
	_inner = WindFx.body(_tips * 5 + 2, 9.0, 0.22, 3.0)
	for mi: MeshInstance3D in [_outer, _inner]:
		(mi.material_override as ShaderMaterial).set_shader_parameter(&"white", 0.62)
		mi.rotation.z = tip
		add_child(mi)
	WindFx.crescent(_outer, WIDE, 0.42, 0.34)
	WindFx.crescent(_inner, WIDE * 0.55, 0.22, 0.20)
	_inner.position.z = 0.34


func _ready() -> void:
	_born = Stepped.tick()
	_show(0.0)
	var root: Node3D = MoveFx.root_near(self)
	if root != null:
		var horn: Vector3 = Vector3(WIDE * 0.44, 0, 0.36).rotated(Vector3.BACK, _outer.rotation.z)
		root.add_child(FxWindTrail.behind(self, PackedVector3Array([horn, Vector3(-horn.x, -horn.y, horn.z)]), 0.07, 9, _born))


func _process(_delta: float) -> void:
	var age: float = Stepped.age(_born)
	if age != _shown:
		_show(age)


func _show(age: float) -> void:
	_shown = age
	var open: float = Stepped.along(OPEN, age)
	_outer.scale = Vector3(open, open, 1.0)
	_inner.scale = _outer.scale
