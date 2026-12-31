extends SceneTree
## Renders clips as strips of their drawings, to judge posing.
##   godot --path . --resolution 1920x1080 -s tools/rig/pose_sheet.gd -- out.png <trade> <clip>[,<clip>...] [yaw=35] [tilt=8] [gap=1.9] [black=0]
## yaw 0 is face on, 90 from the fighter's left side, 180 from behind, which
## is where the player sits. black=1 draws bare outlines on white.


func _initialize() -> void:
	await process_frame
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var opt: Dictionary[String, String] = {"yaw": "35", "tilt": "8", "gap": "1.9", "black": "0"}
	for a: String in args:
		if a.contains("="):
			opt[a.get_slice("=", 0)] = a.get_slice("=", 1)
	var trade: StringName = StringName(args[1])
	var gap: float = float(opt["gap"])
	var black: bool = opt["black"] == "1"
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color.WHITE if black else Color("d9ccb0")
	root.add_child(env)
	root.msaa_3d = Viewport.MSAA_4X
	var strips: PackedStringArray = args[2].split(",")
	var most: int = 1
	var shown: Array[Array] = []
	for clip_name: String in strips:
		var clip: RigClip = RigLibrary.clip(trade, StringName(clip_name))
		if clip == null:
			push_error("no clip %s" % clip_name)
			continue
		var timing: Vector3i = _timing(trade, clip_name)
		var total: float = timing.x + timing.y + timing.z if clip.beats else clip.length
		var count: int = ceili(total / 5.0) + (0 if clip.loop else 1)
		shown.append([clip, timing, count])
		most = maxi(most, count)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	var tall: float = 2.15
	cam.size = maxf(most * gap * 1080.0 / 1920.0, shown.size() * tall)
	cam.rotation_degrees.x = -float(opt["tilt"])
	# Everything well above the floor: the paint darkens what is under it.
	cam.position = cam.basis.z * 9.0 + Vector3(0, 40, 0)
	root.add_child(cam)
	for row: int in shown.size():
		var clip: RigClip = shown[row][0]
		for i: int in int(shown[row][2]):
			var body := RigBody.new()
			root.add_child(body)
			body.build(trade, RigPalette.default_look(trade))
			var spot: Vector3 = Vector3(0, 40, 0) + cam.basis.x * ((i - (int(shown[row][2]) - 1) * 0.5) * gap) + cam.basis.y * (((shown.size() - 1) * 0.5 - row) * tall - 0.85)
			body.position = spot
			body.rotation_degrees.y = 180.0 + float(opt["yaw"])
			var light: Vector3 = body.basis.inverse() * RigBody.key_light_for(cam) if false else RigBody.key_light_for(cam)
			body.set_key_light(light)
			for k: int in i + 1:
				var at: float = k * 5.0
				body.show_pose(clip.sample(RigClip.beat_at(at, shown[row][1]) if clip.beats else at), k == 0)
			if black:
				var flat := StandardMaterial3D.new()
				flat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				flat.albedo_color = Color.BLACK
				for mesh: Node in body.find_children("*", "MeshInstance3D", true, false):
					(mesh as MeshInstance3D).material_override = flat
			var label := Label3D.new()
			label.text = "%d" % (i * 5)
			label.font_size = 40
			label.modulate = Color("3a2a2a")
			label.position = spot - cam.basis.y * 0.16 + cam.basis.z * 1.5
			label.basis = cam.basis
			root.add_child(label)
	for k: int in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(args[0])
	print("sheet %s" % args[2])
	quit()


static func _timing(trade: StringName, clip_name: String) -> Vector3i:
	for m: MoveData in ElementRegistry.get_element(trade).moves.values():
		if clip_name.begins_with(String(m.id)):
			if clip_name.ends_with(":send"):
				return Vector3i(int(m.params.get("launch_startup", 10)), 1, int(m.params.get("launch_recovery", 12)))
			return Vector3i(m.startup, m.active, m.recovery)
	return Vector3i(10, 3, 12)
