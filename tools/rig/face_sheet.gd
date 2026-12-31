extends SceneTree
## One fighter's head in every expression, from the front quarter and in
## profile, for judging the drawn faces.
##   godot --path . --windowed --resolution 1920x1080 -s tools/rig/face_sheet.gd -- out.png <trade> [yaw] [seat]

const EXPRESSIONS: Array[StringName] = [&"calm", &"fierce", &"grit", &"shout", &"pain", &"out"]


func _initialize() -> void:
	await process_frame
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var trade: StringName = StringName(args[1]) if args.size() > 1 else &"earth"
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("d9ccb0")
	root.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 30, 0)
	root.add_child(sun)
	root.msaa_3d = Viewport.MSAA_4X
	var seat: int = int(args[3]) if args.size() > 3 else 0
	var yaws: Array[float] = [28.0, 84.0]
	if args.size() > 2 and args[2] != "both":
		yaws = [float(args[2])]
	var gap: float = 0.40
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = gap * 6.0 * 1080.0 / 1920.0
	cam.position = Vector3(0, 0, 9)
	root.add_child(cam)
	# A card hides each body below the collar, so two rows of heads fit.
	for row: int in yaws.size():
		for i: int in EXPRESSIONS.size():
			var body := RigBody.new()
			root.add_child(body)
			body.build(trade, SeatLooks.look(trade, seat), SeatLooks.kit(trade, seat))
			body.rotation_degrees.y = 180 + yaws[row]
			body.set_key_light(Vector3(0.5, 0.75, 0.5).normalized())
			body.show_pose(RigPose.make({"expression": EXPRESSIONS[i]}), true)
			var cell := Vector3((i - (EXPRESSIONS.size() - 1) * 0.5) * gap, ((yaws.size() - 1) * 0.5 - row) * gap * 1.3, row * 2.0)
			body.position = cell - body.point(&"head") - Vector3(0, 0.10, 0)
			var card := MeshInstance3D.new()
			var quad := QuadMesh.new()
			quad.size = Vector2(gap * 6.2, gap * 1.3)
			card.mesh = quad
			card.material_override = Toon.flat(Color("d9ccb0"))
			card.position = Vector3(0, cell.y - gap * 0.65 - 0.19, cell.z + 0.9)
			if i == 0:
				root.add_child(card)
			var label := Label3D.new()
			label.text = String(EXPRESSIONS[i])
			label.font_size = 26
			label.pixel_size = 0.001
			label.modulate = Color("3a2a2a")
			label.position = Vector3(cell.x, cell.y - 0.215, cell.z + 1.0)
			root.add_child(label)
	for k: int in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(args[0])
	print("face sheet %s" % trade)
	# Leave nothing for the renderer to complain about on the way out.
	for child: Node in root.get_children():
		child.queue_free()
	await process_frame
	quit()
