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


func test_camera_aim_is_helped_a_little() -> void:
	var w: SimWorld = make_world()
	var f: Fighter = add_fighter(w, &"water", Vector2.ZERO)
	var foe: Fighter = add_fighter(w, &"fire", Vector2(1.0, -10))
	add_fighter(w, &"air", Vector2(10, 0))
	var src := LocalInputSource.new(LocalInputSource.Device.GAMEPAD, 1)
	src.aim_mode = LocalInputSource.AimMode.CAMERA
	src.camera = _camera(0.0)
	var r: InputRecord = src.sample(f, w)
	check(r.aim.distance_to(foe.pos2().normalized()) < 0.001, "aims at whoever is near the middle of the view")
	eq(src.aimed_at, foe, "and says so")
	check(not r.squared, "but the body is free")
	foe.set_pos2(Vector2(2.5, -10))
	r = src.sample(f, w)
	check(r.aim.distance_to(Vector2(0, -1)) < 0.001, "14 degrees off at ten metres is a miss, got %s" % r.aim)
	eq(src.aimed_at, null, "nobody there")
	foe.set_pos2(Vector2(0.6, -2.0))
	check(src.sample(f, w).aim.distance_to(foe.pos2().normalized()) < 0.001, "17 degrees off at arm's length is close enough")
	foe.set_pos2(Vector2(0, 3))
	check(src.sample(f, w).aim.distance_to(Vector2(0, -1)) < 0.001, "never at someone behind")


func _follow(f: Fighter, w: SimWorld) -> FollowCamera:
	var cam := FollowCamera.new()
	add_child(cam)
	cam.follow(f, w)
	return cam


func test_the_aim_meets_the_middle_of_the_view() -> void:
	var w: SimWorld = make_world()
	var f: Fighter = add_fighter(w, &"earth", Vector2.ZERO)
	var foe: Fighter = add_fighter(w, &"earth", Vector2(8, 8))
	var src := LocalInputSource.new(LocalInputSource.Device.GAMEPAD, 1)
	src.camera = _follow(f, w)
	var aim: Vector2 = src.sample(f, w).aim
	var at: Vector2 = f.pos2() + aim * LocalInputSource.MEETS_AT
	var there: Vector3 = src.camera.call(&"frame_point", Vector3(at.x, Fighter.CHEST, at.y), 16.0 / 9.0)
	check(absf(there.x) < 0.02, "a shot into the open crosses the middle of the view, %.3f off" % there.x)
	# Someone standing in the middle of the view is hit, near or far.
	for away: float in [2.0, 5.0, 9.0, 16.0]:
		var eye := Vector2(src.camera.global_position.x, src.camera.global_position.z)
		foe.set_pos2(Vector2(eye.x, -away))
		check(src.sample(f, w).aim.distance_to(foe.pos2().normalized()) < 0.001, "%.0f m ahead" % away)


func test_the_lock_keeps_the_body_square() -> void:
	var w: SimWorld = make_world()
	var f: Fighter = add_fighter(w, &"earth", Vector2.ZERO)
	var foe: Fighter = add_fighter(w, &"earth", Vector2(6, 2))
	var src := LocalInputSource.new(LocalInputSource.Device.GAMEPAD, 1)
	var cam: FollowCamera = _follow(f, w)
	src.camera = cam
	check(not cam.lock, "off until the player asks for it")
	check(not src.sample(f, w).squared, "free")
	cam.lock = true
	var r: InputRecord = src.sample(f, w)
	check(r.squared and r.aim.distance_to(foe.pos2().normalized()) < 0.001, "locked: square to them wherever the view is")
	eq(src.aimed_at, foe, "and marked")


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
	check(src.sample(f, w).squared, "and holds the body to it")
	_axis(1, JOY_AXIS_RIGHT_X, 0.0)
