extends TestCase
## LocalInputSource turns device state into world-space records. These feed
## fake key and stick events through Godot's Input singleton. They prove the
## mapping; they cannot prove a real controller feels right.


func _key(code: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = down
	Input.parse_input_event(e)
	Input.flush_buffered_events()


func _axis(pad: int, axis: JoyAxis, value: float) -> void:
	var e := InputEventJoypadMotion.new()
	e.device = pad
	e.axis = axis
	e.axis_value = value
	Input.parse_input_event(e)
	Input.flush_buffered_events()


func _camera(yaw: float) -> Camera3D:
	var cam := Camera3D.new()
	add_child(cam)
	cam.rotation = Vector3(-0.5, yaw, 0)
	cam.position = Vector3(0, 5, 0)
	return cam


func test_keyboard_moves_relative_to_the_camera() -> void:
	var w: SimWorld = make_world()
	var f: Fighter = add_fighter(w, &"water", Vector2.ZERO)
	var src := LocalInputSource.new(LocalInputSource.Device.KEYBOARD_MOUSE)
	src.camera = _camera(0.0)
	_key(KEY_W, true)
	var r: InputRecord = src.sample(f, w)
	_key(KEY_W, false)
	check(r.move.distance_to(Vector2(0, -1)) < 0.01, "W walks away from a camera looking down -Z, got %s" % r.move)
	src.camera.rotation.y = -PI * 0.5
	_key(KEY_W, true)
	_key(KEY_D, true)
	r = src.sample(f, w)
	_key(KEY_W, false)
	_key(KEY_D, false)
	check(r.move.distance_to(Vector2(1, 1).normalized()) < 0.01, "W+D with the camera turned to face +X, got %s" % r.move)
	eq(src.sample(f, w).move, Vector2.ZERO, "released keys stop")


func test_keyboard_buttons_map_to_the_six_inputs() -> void:
	var w: SimWorld = make_world()
	var f: Fighter = add_fighter(w, &"water", Vector2.ZERO)
	var src := LocalInputSource.new(LocalInputSource.Device.KEYBOARD_MOUSE)
	src.camera = _camera(0.0)
	var pairs: Dictionary[Key, int] = {
		KEY_J: InputRecord.LIGHT, KEY_K: InputRecord.HEAVY, KEY_E: InputRecord.RANGED,
		KEY_SHIFT: InputRecord.GUARD, KEY_SPACE: InputRecord.MOBILITY, KEY_Q: InputRecord.SIGNATURE,
	}
	for code: Key in pairs:
		_key(code, true)
		eq(src.sample(f, w).buttons, pairs[code], "key %s" % OS.get_keycode_string(code))
		_key(code, false)
	eq(src.sample(f, w).buttons, 0, "nothing held")


func test_gamepad_stick_has_a_deadzone_and_follows_the_camera() -> void:
	var w: SimWorld = make_world()
	var f: Fighter = add_fighter(w, &"water", Vector2.ZERO)
	var src := LocalInputSource.new(LocalInputSource.Device.GAMEPAD, 3)
	src.camera = _camera(PI)
	_axis(3, JOY_AXIS_LEFT_Y, -0.1)
	eq(src.sample(f, w).move, Vector2.ZERO, "small stick noise is ignored")
	_axis(3, JOY_AXIS_LEFT_Y, -1.0)
	var r: InputRecord = src.sample(f, w)
	check(r.move.distance_to(Vector2(0, 1)) < 0.01, "stick up walks away from a camera looking down +Z, got %s" % r.move)
	_axis(3, JOY_AXIS_TRIGGER_RIGHT, 1.0)
	check(src.sample(f, w).is_down(InputRecord.RANGED), "right trigger is ranged")
	_axis(3, JOY_AXIS_TRIGGER_RIGHT, 0.0)
	_axis(3, JOY_AXIS_LEFT_Y, 0.0)
	var other := LocalInputSource.new(LocalInputSource.Device.GAMEPAD, 2)
	other.camera = src.camera
	_axis(3, JOY_AXIS_LEFT_X, 1.0)
	eq(other.sample(f, w).move, Vector2.ZERO, "pad 2 ignores pad 3's stick")
	_axis(3, JOY_AXIS_LEFT_X, 0.0)


func test_camera_aim_soft_locks_onto_a_target_near_the_centre() -> void:
	var w: SimWorld = make_world()
	var f: Fighter = add_fighter(w, &"water", Vector2.ZERO)
	var near_centre: Fighter = add_fighter(w, &"fire", Vector2(1.5, -10))
	add_fighter(w, &"air", Vector2(10, 0))
	var src := LocalInputSource.new(LocalInputSource.Device.GAMEPAD, 1)
	src.aim_mode = LocalInputSource.AimMode.CAMERA
	src.camera = _camera(0.0)
	var aim: Vector2 = src.sample(f, w).aim
	check(aim.distance_to((near_centre.pos2() - f.pos2()).normalized()) < 0.001, "aims at the fighter near the middle of the view")
	near_centre.set_pos2(Vector2(9, -10))
	aim = src.sample(f, w).aim
	check(aim.distance_to(Vector2(0, -1)) < 0.001, "nobody near the centre: aim straight ahead, got %s" % aim)


func test_shared_camera_gamepad_aims_at_the_nearest_enemy() -> void:
	var w: SimWorld = make_world()
	var f: Fighter = add_fighter(w, &"water", Vector2.ZERO)
	var foe: Fighter = add_fighter(w, &"fire", Vector2(4, 3))
	var src := LocalInputSource.new(LocalInputSource.Device.GAMEPAD, 1)
	src.aim_mode = LocalInputSource.AimMode.POINTER
	src.camera = _camera(0.0)
	check(src.sample(f, w).aim.distance_to(foe.pos2().normalized()) < 0.001, "auto-aim within 14 m")
	_axis(1, JOY_AXIS_RIGHT_X, -1.0)
	check(src.sample(f, w).aim.distance_to(Vector2(-1, 0)) < 0.01, "the right stick overrides it")
	_axis(1, JOY_AXIS_RIGHT_X, 0.0)
