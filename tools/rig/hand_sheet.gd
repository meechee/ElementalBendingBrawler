extends SceneTree
## Every grip of one body on one picture, close up: for each hand the palm,
## the back, the thumb's side and the fingertips.
##   godot --path . -s tools/rig/hand_sheet.gd -- --window=400x360 out.png trade=fire [model=fire] [grips=fist,palm]

const ToolWindow := preload("res://tools/tool_window.gd")
## Where to stand, in hand space: x away from the thumb, y towards the wrist,
## z out of the back.
const VIEWS: Array[Vector3] = [Vector3(-0.15, 0, -1), Vector3(0.1, -0.1, 1), Vector3(-1, 0, 0), Vector3(-0.25, -1, -0.35)]


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	await ToolWindow.open(self, args)
	args = Array(args).filter(func(a: String) -> bool: return not a.begins_with("--"))
	var opt: Dictionary[String, String] = {"trade": "earth", "model": "", "grips": "loose,palm,spread,fist,claw", "size": "0.27"}
	for a: String in args:
		if a.contains("="):
			opt[a.get_slice("=", 0)] = a.get_slice("=", 1)
	var trade := StringName(opt["trade"])
	if opt["model"] != "":
		for outfit: StringName in RigModel.OUTFITS.get(trade, [trade]):
			RigModel.instead[outfit] = StringName(opt["model"])
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("cfc9bb")
	root.add_child(env)
	root.msaa_3d = Viewport.MSAA_4X
	var body := RigBody.new()
	root.add_child(body)
	body.build(trade, RigPalette.default_look(trade), {})
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = float(opt["size"])
	cam.near = 0.01
	root.add_child(cam)
	# Arms out to the sides, well away from the body.
	var arms: Dictionary = {"hand_l": Vector3(-0.36, 0.05, 0.36), "hand_r": Vector3(0.36, 0.05, 0.36)}
	var grips: PackedStringArray = opt["grips"].split(",")
	await RenderingServer.frame_post_draw
	var tile: Vector2i = root.get_texture().get_image().get_size()
	print("tile %s" % tile)
	var sheet := Image.create(tile.x * VIEWS.size() * 2, tile.y * grips.size(), false, Image.FORMAT_RGB8)
	for row: int in grips.size():
		var pose: RigPose = RigPose.make(arms.merged({"grip_l": StringName(grips[row]), "grip_r": StringName(grips[row])}), RigLibrary.clip(&"earth", &"idle").sample(0.0))
		body.show_pose(pose, true)
		for col: int in VIEWS.size() * 2:
			@warning_ignore("integer_division")
			var hand: int = body.model.bone("hand_l" if col < VIEWS.size() else "hand_r")
			var way: Vector3 = VIEWS[col % VIEWS.size()]
			way.x *= 1.0 if col < VIEWS.size() else -1.0
			var space: Basis = body.bones[hand].basis * (body.model.turns[hand] as Basis)
			var middle: Vector3 = body.bones[hand].origin + space * Vector3(0, -0.075, 0)
			cam.look_at_from_position(middle + (space * way).normalized() * 0.22, middle, space * (Vector3(0, -1, 0) if absf(way.y) < 0.9 else Vector3(0, 0, 1)))
			body.set_key_light(RigBody.key_light_for(cam))
			await process_frame
			await RenderingServer.frame_post_draw
			var shot: Image = root.get_texture().get_image()
			shot.convert(Image.FORMAT_RGB8)
			sheet.blit_rect(shot, Rect2i(Vector2i.ZERO, tile), Vector2i(col * tile.x, row * tile.y))
	sheet.save_png(args[0])
	print("hands %s" % args[0])
	quit()
