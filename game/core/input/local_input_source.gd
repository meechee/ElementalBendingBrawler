class_name LocalInputSource
extends InputSource
## A keyboard and mouse, or a gamepad, on this machine. Turns raw device
## state into a world-space InputRecord using the camera, so "up" on the
## stick is always "away from the camera".

enum Device { KEYBOARD_MOUSE, GAMEPAD }
enum AimMode {
	CAMERA,   ## Third person: aim at the middle of the view, with a little help.
	POINTER,  ## Shared camera: aim at the mouse, or with the right stick.
}

const DEADZONE: float = 0.25
## How far off the middle of the view someone may be and still be the one
## aimed at, in degrees: generous at arm's length, slight across the arena.
const HELP_NEAR: float = 22.0
const HELP_FAR: float = 7.0
## Distances from the fighter those two belong to, and the longest of all.
const HELP_FROM: Vector2 = Vector2(2.5, 10.0)
const HELP_RANGE: float = 26.0
## With nobody there the aim meets the middle of the view this far ahead: the
## camera looks over one shoulder, so the two are not the same line.
const MEETS_AT: float = 12.0

var device: Device = Device.KEYBOARD_MOUSE
var pad: int = 0
var aim_mode: AimMode = AimMode.CAMERA
var camera: Camera3D
## Whoever the aim is on right now, for the mark on the display.
var aimed_at: Fighter


func _init(device_kind: Device = Device.KEYBOARD_MOUSE, pad_index: int = 0) -> void:
	device = device_kind
	pad = pad_index


func sample(fighter: Fighter, world: SimWorld) -> InputRecord:
	var r := InputRecord.new()
	var stick := Vector2.ZERO
	var look := Vector2.ZERO
	if device == Device.KEYBOARD_MOUSE:
		stick.x = float(_key(KEY_D)) - float(_key(KEY_A))
		stick.y = float(_key(KEY_W)) - float(_key(KEY_S))
		_put(r, InputRecord.LIGHT, Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or _key(KEY_J))
		_put(r, InputRecord.HEAVY, Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) or _key(KEY_K))
		_put(r, InputRecord.RANGED, _key(KEY_E) or _key(KEY_L))
		_put(r, InputRecord.GUARD, _key(KEY_SHIFT))
		_put(r, InputRecord.MOBILITY, _key(KEY_SPACE))
		_put(r, InputRecord.SIGNATURE, _key(KEY_Q))
	else:
		stick = Vector2(Input.get_joy_axis(pad, JOY_AXIS_LEFT_X), -Input.get_joy_axis(pad, JOY_AXIS_LEFT_Y))
		look = Vector2(Input.get_joy_axis(pad, JOY_AXIS_RIGHT_X), -Input.get_joy_axis(pad, JOY_AXIS_RIGHT_Y))
		if stick.length() < DEADZONE:
			stick = Vector2.ZERO
		_put(r, InputRecord.LIGHT, Input.is_joy_button_pressed(pad, JOY_BUTTON_X))
		_put(r, InputRecord.HEAVY, Input.is_joy_button_pressed(pad, JOY_BUTTON_Y))
		_put(r, InputRecord.RANGED, Input.get_joy_axis(pad, JOY_AXIS_TRIGGER_RIGHT) > 0.5
			or Input.is_joy_button_pressed(pad, JOY_BUTTON_RIGHT_SHOULDER))
		_put(r, InputRecord.GUARD, Input.get_joy_axis(pad, JOY_AXIS_TRIGGER_LEFT) > 0.5
			or Input.is_joy_button_pressed(pad, JOY_BUTTON_LEFT_SHOULDER))
		_put(r, InputRecord.MOBILITY, Input.is_joy_button_pressed(pad, JOY_BUTTON_A))
		_put(r, InputRecord.SIGNATURE, Input.is_joy_button_pressed(pad, JOY_BUTTON_B))

	var forward := Vector2(0, -1)
	var right := Vector2(1, 0)
	if camera != null and is_instance_valid(camera):
		var basis: Basis = camera.global_transform.basis
		var f3: Vector3 = -basis.z
		var flat := Vector2(f3.x, f3.z)
		if flat.length_squared() < 0.01:
			flat = Vector2(basis.y.x, basis.y.z)
		forward = flat.normalized()
		right = Vector2(-forward.y, forward.x)
	var locked: Fighter = (camera as FollowCamera).locked_on() \
		if aim_mode == AimMode.CAMERA and camera is FollowCamera else null
	# With the lock on, up is towards them and sideways goes round them,
	# wherever the camera has swung to.
	var walk: Vector2 = forward
	if locked != null and locked.pos2().distance_to(fighter.pos2()) > 0.3:
		walk = (locked.pos2() - fighter.pos2()).normalized()
	r.move = (Vector2(-walk.y, walk.x) * stick.x + walk * stick.y).limit_length(1.0)

	aimed_at = null
	if aim_mode == AimMode.CAMERA:
		if locked != null:
			aimed_at = locked
			r.aim = (locked.pos2() - fighter.pos2()).normalized()
			r.squared = true
		else:
			r.aim = _view_aim(fighter, world, forward)
	elif device == Device.KEYBOARD_MOUSE:
		r.aim = _pointer_aim(fighter)
	elif look.length() > 0.4:
		r.aim = (right * look.x + forward * look.y).normalized()
		r.squared = true
	else:
		var near: Fighter = world.nearest_enemy(fighter, true)
		if near != null and near.pos2().distance_to(fighter.pos2()) < 14.0:
			r.aim = (near.pos2() - fighter.pos2()).normalized()
	return r


## Towards whatever is in the middle of the view: the enemy nearest to it if
## one is close enough, or else a spot MEETS_AT metres on.
func _view_aim(fighter: Fighter, world: SimWorld, forward: Vector2) -> Vector2:
	var me: Vector2 = fighter.pos2()
	var eye: Vector2 = me
	if camera is FollowCamera:
		eye = Vector2(camera.global_position.x, camera.global_position.z)
	var behind: float = (me - eye).dot(forward)
	var best: Vector2 = (eye + forward * (behind + MEETS_AT) - me).normalized()
	var best_share: float = 1.0
	for enemy: Fighter in world.enemies_of(fighter):
		var off: Vector2 = enemy.pos2() - me
		var d: float = off.length()
		if d < 0.3 or d > HELP_RANGE or off.dot(forward) < 0.0:
			continue
		if world.ground.hides(enemy, fighter):
			# The aim must not point at someone the steam hides.
			continue
		var help: float = lerpf(HELP_NEAR, HELP_FAR, smoothstep(HELP_FROM.x, HELP_FROM.y, d))
		var share: float = absf(forward.angle_to(enemy.pos2() - eye)) / deg_to_rad(help)
		if share < best_share:
			best_share = share
			best = off / d
			aimed_at = enemy
	return best


func _pointer_aim(fighter: Fighter) -> Vector2:
	if camera == null or not is_instance_valid(camera):
		return Vector2.ZERO
	var mouse: Vector2 = camera.get_viewport().get_mouse_position()
	var origin: Vector3 = camera.project_ray_origin(mouse)
	var dir: Vector3 = camera.project_ray_normal(mouse)
	if absf(dir.y) < 0.0001:
		return Vector2.ZERO
	var t: float = (Fighter.CHEST - origin.y) / dir.y
	if t <= 0.0:
		return Vector2.ZERO
	var point: Vector3 = origin + dir * t
	var off := Vector2(point.x, point.z) - fighter.pos2()
	return off.normalized() if off.length_squared() > 0.01 else Vector2.ZERO


static func _key(code: Key) -> bool:
	return Input.is_physical_key_pressed(code)


static func _put(r: InputRecord, button: int, down: bool) -> void:
	if down:
		r.buttons |= button
