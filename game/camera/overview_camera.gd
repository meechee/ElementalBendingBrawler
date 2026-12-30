class_name OverviewCamera
extends Camera3D
## Shared camera for when no single fighter owns the screen: several players
## on one machine, bot-only matches and screenshots. Frames everyone still
## standing.

var world: SimWorld
var yaw: float = 0.0
## Fixed framing for screenshots; zero means frame the fighters.
var fixed_height: float = 0.0

var _centre: Vector3 = Vector3.ZERO
var _height: float = 22.0
var _shake: float = 0.0


func _ready() -> void:
	fov = 50.0
	far = 400.0
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_place(1.0)


func add_shake(amount: float) -> void:
	_shake = minf(0.6, _shake + amount)


func _process(delta: float) -> void:
	_shake = maxf(0.0, _shake - delta * 1.8)
	_place(clampf(delta * 3.0, 0.0, 1.0))


func _place(blend: float) -> void:
	var centre := Vector3.ZERO
	var spread: float = 6.0
	if world != null:
		var alive: Array[Fighter] = world.living()
		if not alive.is_empty():
			for f: Fighter in alive:
				centre += f.pos
			centre /= alive.size()
			for f: Fighter in alive:
				spread = maxf(spread, f.pos.distance_to(centre))
	var height: float = fixed_height if fixed_height > 0.0 else clampf(spread * 1.25 + 8.0, 13.0, 30.0)
	_centre = _centre.lerp(centre * 0.85, blend)
	_height = lerpf(_height, height, blend)
	var back := Vector3(sin(yaw), 0, cos(yaw))
	var eye: Vector3 = _centre + Vector3.UP * _height + back * _height * 0.62
	if _shake > 0.0:
		var d: int = Stepped.drawing()
		eye += Vector3(float(hash([d, 1]) % 100) / 100.0 - 0.5, float(hash([d, 2]) % 100) / 100.0 - 0.5, 0) * _shake
	global_position = eye
	look_at(_centre + Vector3(0, 0.8, 0))
