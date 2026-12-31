extends SceneTree
## Contact sheet of the four fighters, for judging the models.
## xvfb-run godot --path . --resolution 1920x1080 -s tools/rig/sheet.gd -- out.png [yaw] [zoom] [height] [trade,trade,...]
## Naming a trade twice shows its first and second seat.


func _initialize() -> void:
	await process_frame
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var yaw: float = float(args[1]) if args.size() > 1 else 25.0
	var size: float = float(args[2]) if args.size() > 2 else 2.1
	var height: float = float(args[3]) if args.size() > 3 else 0.92
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("d9ccb0")
	root.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 30, 0)
	root.add_child(sun)
	root.msaa_3d = Viewport.MSAA_4X
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = size
	cam.position = Vector3(0, height, 5)
	root.add_child(cam)
	var i: int = 0
	var trades: Array[StringName] = [&"earth", &"water", &"air", &"fire"]
	if args.size() > 4:
		trades.assign(Array(args[4].split(",")).map(func(t: String) -> StringName: return StringName(t)))
	var seen: Dictionary[StringName, int] = {}
	for trade: StringName in trades:
		var body := RigBody.new()
		root.add_child(body)
		var nth: int = seen.get(trade, 0)
		seen[trade] = nth + 1
		body.build(trade, SeatLooks.look(trade, nth), SeatLooks.kit(trade, nth))
		body.position.x = (i - (trades.size() - 1) * 0.5) * size * 0.42
		body.rotation_degrees.y = 180 + yaw
		body.set_key_light(Vector3(0.5, 0.75, 0.5).normalized())
		i += 1
	for k: int in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(args[0])
	quit()
