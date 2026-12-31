extends SceneTree
## Looks closely at one body: a row of poses from any side.
##   godot --path . -s tools/rig/figure_sheet.gd -- --window=1920x1080 out.png key=value ...
## trade=earth      whose clips and colours
## model=trial      a model file to show instead of the trade's own
## poses=rest,idle:0,earth_masons_three:3:1   clip:tick, or clip:beat for a
##                  move; rest is how it was modelled
## yaw=30[,120]     one row for each; 0 is face on, 90 its left side
## size=2.1 x=0 y=0.92 tilt=5           what the picture covers, metres
## on=hand_r        centre on a bone instead of x and y
## gap=1.5          metres between two poses
## grip=fist        close both hands this way
## black=1          bare outlines
## paint=tunic:2f7a50,sash:b7955c       other colours for some of its parts
## hide=tail,temple                     leave out what hangs on these strands
## flat=1           no shadows
## seat=0,1         as the first, second... fighter of the trade in a match, pose by pose

const ToolWindow := preload("res://tools/tool_window.gd")


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	await ToolWindow.open(self, args)
	args = Array(args).filter(func(a: String) -> bool: return not a.begins_with("--"))
	var opt: Dictionary[String, String] = {"trade": "earth", "model": "", "poses": "rest,idle:0", "yaw": "30", "size": "2.1", "x": "0", "y": "0.92",
		"tilt": "5", "on": "", "gap": "1.5", "grip": "", "black": "0", "face": "", "paint": "", "hide": "", "flat": "0", "seat": "0"}
	for a: String in args:
		if a.contains("="):
			opt[a.get_slice("=", 0)] = a.get_slice("=", 1)
	var trade := StringName(opt["trade"])
	if opt["model"] != "":
		RigModel.instead[trade] = StringName(opt["model"])
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color.WHITE if opt["black"] == "1" else Color("cfc9bb")
	root.add_child(env)
	root.msaa_3d = Viewport.MSAA_4X
	var paint: Dictionary = {}
	for one: String in opt["paint"].split(",", false):
		paint[StringName(one.get_slice(":", 0))] = Color(one.get_slice(":", 1))
	var yaws: PackedStringArray = opt["yaw"].split(",")
	var poses: PackedStringArray = opt["poses"].split(",")
	var seats: PackedStringArray = opt["seat"].split(",")
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = float(opt["size"]) * yaws.size()
	cam.rotation_degrees.x = -float(opt["tilt"])
	cam.position = Vector3(0, 40, 0) + cam.basis.z * 9.0
	root.add_child(cam)
	for row: int in yaws.size():
		for i: int in poses.size():
			var body := RigBody.new()
			root.add_child(body)
			var seat: int = int(seats[i % seats.size()])
			body.build(trade, SeatLooks.look(trade, seat), SeatLooks.kit(trade, seat).merged(paint, true))
			var centre := Vector3(float(opt["x"]), float(opt["y"]), 0)
			var spot: Vector3 = Vector3(0, 40, 0) + cam.basis.x * ((i - (poses.size() - 1) * 0.5) * float(opt["gap"])) \
				+ cam.basis.y * (((yaws.size() - 1) * 0.5 - row) * float(opt["size"]))
			body.rotation_degrees.y = 180.0 + float(yaws[row])
			body.set_key_light(RigBody.key_light_for(cam))
			_show(body, trade, poses[i], opt)
			for strand: String in opt["hide"].split(",", false):
				for b: int in body.model.bone_names.size():
					if body.model.bone_names[b].begins_with(strand):
						body.skeleton.set_bone_pose_scale(b, Vector3.ONE * 0.0001)
			if opt["flat"] == "1":
				for m: ShaderMaterial in body.materials:
					m.set_shader_parameter(&"band_edge", -9.0)
			if opt["on"] != "":
				centre = body.basis * body.bones[body.model.bone(opt["on"])].origin
				centre += body.basis * (body.bones[body.model.bone(opt["on"])].basis * Vector3(0, -0.07, 0) if opt["on"].begins_with("hand") else Vector3.ZERO)
				body.position = spot - centre
			else:
				body.position = spot - cam.basis.x * centre.x - cam.basis.y * centre.y
			if opt["black"] == "1":
				var flat := StandardMaterial3D.new()
				flat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				flat.albedo_color = Color.BLACK
				for mesh: Node in body.find_children("*", "MeshInstance3D", true, false):
					(mesh as MeshInstance3D).material_override = flat
	for k: int in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(args[0])
	print("sheet %s" % args[0])
	quit()


func _show(body: RigBody, trade: StringName, what: String, opt: Dictionary[String, String]) -> void:
	if what == "rest":
		for i: int in body.model.bone_names.size():
			body.skeleton.set_bone_pose_position(i, body.model.bone_rests[i])
			body.skeleton.set_bone_pose_rotation(i, Quaternion.IDENTITY)
			body.bones[i] = Transform3D(Basis.IDENTITY, body.model.bone_rests[i])
		return
	# The clip's own name may have a colon in it: earth_masons_three:3.
	var which: String = what.substr(0, what.rfind(":"))
	var clip: RigClip = RigLibrary.clip(trade, StringName(which))
	if clip == null:
		push_error("no clip %s" % what)
		return
	var pose: RigPose = clip.sample(float(what.substr(what.rfind(":") + 1)), _timing(trade, which))
	if opt["grip"] != "":
		pose = RigPose.make({"grip_l": StringName(opt["grip"]), "grip_r": StringName(opt["grip"])}, pose)
	if opt["face"] != "":
		pose = RigPose.make({"expression": StringName(opt["face"])}, pose)
	body.show_pose(pose, true)


static func _timing(trade: StringName, clip_name: String) -> Vector3i:
	for m: MoveData in ElementRegistry.get_element(trade).moves.values():
		if clip_name.begins_with(String(m.id)):
			return Vector3i(m.startup, m.active, m.recovery)
	return Vector3i(10, 3, 12)
