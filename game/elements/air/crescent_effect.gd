extends Node3D
## Bent Reed: a crescent of wind as wide as a doorway, laid over into the
## bend, a second one inside it, and two long lines off its horns that keep
## the whole of its curve on show behind it.

const OPEN: Array[float] = [0.40, 0.80, 1.0, 1.05]
## How far over it lies in a bend, radians.
const LEANS: float = 0.7

var _parts: Array[MeshInstance3D] = []
var _whole: Node3D
var _wide: float = 1.2
var _born: int = 0
var _shown: float = -1.0


func setup(_def: ElementDef, data: MoveData) -> void:
	_wide = data.radius * 2.0
	_whole = Node3D.new()
	add_child(_whole)
	for i: int in 3:
		var mi: MeshInstance3D = WindFx.body(i * 13 + 4, 14.0, [0.5, 0.45, 0.4][i])
		WindFx.crescent(mi, _wide * [1.0, 0.72, 0.42][i], [0.52, 0.36, 0.20][i], [0.60, 0.38, 0.24][i], 15)
		mi.position = Vector3(0, [0.0, 0.03, -0.02][i], [0.0, 0.34, 0.62][i])
		_whole.add_child(mi)
		_parts.append(mi)


func _ready() -> void:
	_born = Stepped.tick()
	_show(0.0)
	var root: Node3D = MoveFx.root_near(self)
	if root != null:
		root.add_child(FxWindTrail.behind(self, PackedVector3Array([Vector3(_wide * 0.48, 0, 0.45), Vector3(-_wide * 0.48, 0, 0.45),
			Vector3(_wide * 0.05, 0.05, 0.6)]), 0.30, 24, _born))


func _process(_delta: float) -> void:
	var age: float = Stepped.age(_born)
	if age != _shown:
		_show(age)


func _show(age: float) -> void:
	_shown = age
	_whole.scale = Vector3.ONE * Stepped.along(OPEN, age)
	var shot := get_parent() as Projectile
	var bend: float = shot.curve if shot != null else 0.0
	_whole.rotation.z = lerpf(_whole.rotation.z, -signf(bend) * LEANS if bend != 0.0 else 0.12 * sin(age * 1.4), 0.6)


## At the end of its reach it comes apart (see Projectile.see_out()).
func thin_out(gone: float) -> void:
	for mi: MeshInstance3D in _parts:
		WindFx.wear(mi, gone)
