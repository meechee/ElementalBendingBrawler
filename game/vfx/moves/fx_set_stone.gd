class_name FxSetStone
extends Node3D
## A squared block a Stonewright brings to a scene: it comes up out of the
## floor to be stood or sat on, or arrives on a shoulder and is let drop. It
## is scenery. Nothing in the match knows about it, and it sinks back into the
## floor when the scene is over.

const RISE: Array[float] = [-0.7, 0.16, -0.04, 0.0]
const SINK: Array[float] = [-0.12, -0.45, -0.85, -1.3]

var element: ElementDef
var seed_value: int = 0
var block := Vector3(0.6, 0.4, 0.5)
var _stone: Node3D
var _born: int = -1
var _left: int = -1
var _drawn: int = -1
## Carried: whose shoulder it is on, the drawing it is let go on, and where
## it comes down.
var _porter: FighterRig
var _let_go: int = 0
var _lands := Vector3.ZERO
var _thrown := Transform3D.IDENTITY


static func make(def: ElementDef, seed_number: int, size: Vector3) -> FxSetStone:
	var s := FxSetStone.new()
	s.element = def
	s.seed_value = seed_number
	s.block = size
	return s


## Ride on this fighter's right shoulder for so many ticks, then drop.
func carry(porter: FighterRig, ticks: int, lands: Vector3) -> void:
	_porter = porter
	_let_go = ticks / Sim.POSE_TICKS
	_lands = lands


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_born = Stepped.drawing()
	_stone = EarthFx.block(block, seed_value, element, 0.0, 1.0)
	add_child(_stone)
	if _porter == null:
		_break_floor(0.75)
	_draw()


## The scene is over: go back into the floor.
func leave() -> void:
	if _left < 0:
		_left = Stepped.drawing()


func _process(_delta: float) -> void:
	_draw()


func _draw() -> void:
	var now: int = Stepped.drawing()
	if _left >= 0:
		var gone: int = now - _left
		if gone >= SINK.size() or gone < 0:
			queue_free()
			return
		_stone.global_position.y = block.y * (0.5 + SINK[gone])
		return
	var age: int = now - _born
	if _porter == null:
		_stone.position.y = block.y * (0.5 + RISE[clampi(age, 0, RISE.size() - 1)])
		return
	if not is_instance_valid(_porter):
		queue_free()
		return
	if age < _let_go:
		# Up on the pad, one hand on it, turning with the shoulders.
		var chest: Transform3D = _porter.place(&"chest")
		_stone.global_transform = Transform3D(chest.basis.orthonormalized() * Basis(Vector3.UP, 0.25), chest * Vector3(0.27, 0.37 + block.y * 0.5, 0.05))
		_thrown = _stone.global_transform
		return
	var fall: int = age - _let_go
	var rest := Transform3D(Basis(Vector3.UP, rotation.y + 0.5), _lands + Vector3(0, block.y * 0.5, 0))
	match fall:
		0:
			_stone.global_transform = _thrown.interpolate_with(rest, 0.45)
			_stone.global_position.y = _thrown.origin.y + 0.10
		1:
			_stone.global_transform = Transform3D(rest.basis * Basis(Vector3.RIGHT, 0.10), rest.origin + Vector3(0, -0.10, 0))
			if _drawn != now:
				_break_floor(1.25)
		2:
			_stone.global_transform = Transform3D(rest.basis * Basis(Vector3.RIGHT, -0.04), rest.origin + Vector3(0, -0.02, 0))
		_:
			_stone.global_transform = Transform3D(rest.basis, rest.origin + Vector3(0, -0.05, 0))
	_drawn = now


func _break_floor(size: float) -> void:
	var at: Vector3 = _lands if _porter != null else global_position
	for fx: Node3D in [FxCrack.make(size, seed_value, element), FxDust.make(size, seed_value + 2)]:
		get_parent().add_child.call_deferred(fx)
		fx.position = Vector3(at.x, 0.0, at.z)
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam != null and cam.has_method(&"add_shake"):
		cam.call(&"add_shake", 0.12 * size)
