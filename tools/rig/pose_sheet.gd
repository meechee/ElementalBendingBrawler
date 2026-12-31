extends SceneTree
## Renders one clip as a strip of its drawings, to judge posing.
##   godot --path . --resolution 1920x1080 -s tools/rig/pose_sheet.gd -- out.png <trade> <clip> [yaw] [startup,active,recovery]


func _initialize() -> void:
	await process_frame
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var trade: StringName = StringName(args[1])
	var clip: RigClip = RigLibrary.clip(trade, StringName(args[2]))
	var yaw: float = float(args[3]) if args.size() > 3 else 35.0
	var timing := Vector3i(10, 3, 12)
	var move: MoveData = null
	for m: MoveData in ElementRegistry.get_element(trade).moves.values():
		if String(args[2]).begins_with(String(m.id)):
			move = m
			timing = Vector3i(m.startup, m.active, m.recovery)
	if args.size() > 4:
		var parts: PackedStringArray = args[4].split(",")
		timing = Vector3i(int(parts[0]), int(parts[1]), int(parts[2]))
	var total: float = timing.x + timing.y + timing.z if clip.beats else clip.length
	var count: int = ceili(total / 5.0) + (0 if clip.loop else 1)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("d9ccb0")
	root.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 30, 0)
	root.add_child(sun)
	root.msaa_3d = Viewport.MSAA_4X
	var per_row: int = mini(count, 7)
	var rows: int = ceili(float(count) / per_row)
	var gap: float = 1.5
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = maxf(per_row * gap * 1080.0 / 1920.0, rows * 2.15)
	cam.position = Vector3(0, 0, 9)
	root.add_child(cam)
	for i: int in count:
		var body := RigBody.new()
		root.add_child(body)
		body.build(trade, RigPalette.default_look(trade), RigPalette.default_tints(trade))
		body.position = Vector3((i % per_row - (per_row - 1) * 0.5) * gap, (rows - 1) * 1.05 - (i / per_row) * 2.1 - 0.95, 0)
		body.rotation_degrees.y = 180 + yaw
		body.set_key_light(Vector3(0.5, 0.75, 0.5).normalized())
		for k: int in i + 1:
			var at: float = k * 5.0
			body.show_pose(clip.sample(RigClip.beat_at(at, timing) if clip.beats else at), k == 0)
		var label := Label3D.new()
		label.text = "%d" % (i * 5)
		label.font_size = 48
		label.modulate = Color("3a2a2a")
		label.position = body.position + Vector3(0, -0.12, 0.5)
		root.add_child(label)
	for k: int in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(args[0])
	print("sheet %s drawings=%d timing=%s" % [args[2], count, timing])
	quit()
