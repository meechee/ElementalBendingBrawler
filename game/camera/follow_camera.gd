class_name FollowCamera
extends Camera3D
## Third-person camera: behind and a little above one fighter, widening as
## the nearest opponent gets further away, and pulling in when cover is in
## the way. Mouse or right stick turns it.

const MOUSE_SENSITIVITY: float = 0.0028
const STICK_SPEED: float = 2.6
const BASE_DISTANCE: float = 6.2
const MAX_EXTRA: float = 4.5
const HEIGHT: float = 2.3
const SHOULDER: float = 0.7

var target: Fighter
var world: SimWorld
## Gamepad index that turns the camera, or -1 for the mouse.
var pad: int = -1
var yaw: float = 0.0
var pitch: float = -0.28

var _distance: float = BASE_DISTANCE
var _shake: float = 0.0


func _ready() -> void:
	fov = 62.0
	far = 400.0
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


func follow(fighter: Fighter, sim_world: SimWorld) -> void:
	target = fighter
	world = sim_world
	yaw = atan2(-fighter.facing.x, -fighter.facing.y)
	_place(1.0)


func add_shake(amount: float) -> void:
	_shake = minf(0.6, _shake + amount)


# _input, not _unhandled_input: with the mouse captured the pointer sits in
# the middle of the screen, and a HUD control there must not eat the look.
func _input(event: InputEvent) -> void:
	if pad >= 0 or not (event is InputEventMouseMotion):
		return
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return
	var motion := event as InputEventMouseMotion
	yaw -= motion.relative.x * MOUSE_SENSITIVITY
	pitch = clampf(pitch - motion.relative.y * MOUSE_SENSITIVITY, -0.9, 0.15)


func _process(delta: float) -> void:
	if target == null or not is_instance_valid(target):
		return
	if pad >= 0:
		var x: float = Input.get_joy_axis(pad, JOY_AXIS_RIGHT_X)
		var y: float = Input.get_joy_axis(pad, JOY_AXIS_RIGHT_Y)
		if absf(x) > 0.2:
			yaw -= x * STICK_SPEED * delta
		if absf(y) > 0.2:
			pitch = clampf(pitch - y * STICK_SPEED * 0.6 * delta, -0.9, 0.15)
	_shake = maxf(0.0, _shake - delta * 1.8)
	_place(clampf(delta * 8.0, 0.0, 1.0))


func _place(blend: float) -> void:
	var centre: Vector3 = target.get_global_transform_interpolated().origin if target.is_inside_tree() else target.pos
	var want: float = BASE_DISTANCE
	if world != null:
		var near: Fighter = world.nearest_enemy(target)
		if near != null:
			want += clampf((near.pos2().distance_to(target.pos2()) - 6.0) * 0.3, 0.0, MAX_EXTRA)
	var back := Vector3(sin(yaw), 0, cos(yaw))
	var right := Vector3(cos(yaw), 0, -sin(yaw))
	var focus: Vector3 = centre + Vector3(0, 1.5, 0) + right * SHOULDER
	var arm: Vector3 = (back * cos(pitch) + Vector3.UP * -sin(pitch)).normalized()
	# Pull in if cover stands between the fighter and the camera.
	if world != null:
		var from := Vector2(focus.x, focus.z)
		var to: Vector2 = from + Vector2(arm.x, arm.z) * want
		var hit: Dictionary = world.collision.sweep_circle(from, to, 0.35, focus.y)
		if not hit.is_empty():
			want = maxf(0.4, want * float(hit["t"]) - 0.15)
	_distance = lerpf(_distance, want, blend) if want > _distance else want
	# When squeezed against a wall or pillar, rise and look down instead of
	# pushing through it.
	var squeeze: float = clampf((BASE_DISTANCE - _distance) / BASE_DISTANCE, 0.0, 1.0)
	var eye: Vector3 = focus + arm * _distance + Vector3(0, HEIGHT - 1.5 + squeeze * 2.4, 0)
	if _shake > 0.0:
		var d: int = Stepped.drawing()
		eye += Vector3(float(hash([d, 1]) % 100) / 100.0 - 0.5, float(hash([d, 2]) % 100) / 100.0 - 0.5, 0) * _shake
	global_position = eye
	look_at(focus + Vector3(0, 0.25 - squeeze * 1.2, 0) - arm * 4.0)
