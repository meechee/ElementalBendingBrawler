extends SceneTree
## One picture of one moment of a take, from a camera placed by hand: for
## setting the game beside a painting, and for looking hard at one drawing.
## Everything in it is the game's own: the real move, stepped by the real
## simulation, on the move viewer's stage.
##
##   godot --path . --windowed --resolution 1920x822 --fixed-fps 60 -s tools/look_shot.gd -- \
##       <out.png> [trade=earth] [take=ranged] [at=60 or at=40,45,50] [face=left] [turn=0] [tilt=4]
##       [distance=4] [fov=38] [x=0] [y=1.1] [z=0] [roll=0] [solo=1] [tier=high] [seat=0] [partner=1]
##
## x is metres in front of the fighter, y is height, z is metres towards the
## camera's side. With several moments, the tick is added to the file name.


func _initialize() -> void:
	await process_frame
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var out: String = args[0] if args.size() > 0 else "build/shots/look.png"
	var opt: Dictionary[String, String] = {"trade": "earth", "take": "ranged", "at": "60", "face": "right", "turn": "0", "tilt": "4",
		"distance": "4", "fov": "38", "x": "0", "y": "1.1", "z": "0", "roll": "0", "solo": "0", "tier": "high",
		"seat": "0", "partner": "-1"}
	for a: String in args:
		var eq: int = a.find("=")
		if eq > 0:
			opt[a.substr(0, eq)] = a.substr(eq + 1)
	DirAccess.make_dir_recursive_absolute(out.get_base_dir())
	GraphicsSettings.apply(GraphicsSettings.tier(StringName(opt["tier"])), root)
	var stage := MoveStage.new()
	stage.seat = int(opt["seat"])
	stage.partner_seat = int(opt["partner"])
	if opt["face"] == "left":
		stage.axis = Vector2(-1.0, 0.0)
	root.add_child(stage)
	stage.build(StringName(opt["trade"]))
	stage.playing = false
	var cam := Camera3D.new()
	cam.fov = float(opt["fov"])
	cam.near = 0.05
	cam.far = 300.0
	stage.add_child(cam)
	cam.current = true
	stage.set_camera(cam)
	stage.select(stage.take_named(StringName(opt["take"])))
	# Where each beat of the take begins, to help pick a moment.
	var beats: String = ""
	for i: int in range(1, stage.take.beats.size()):
		if stage.take.beats[i] != stage.take.beats[i - 1]:
			beats += " %d:%s" % [i, ["none", "gather", "strike", "settle"][stage.take.beats[i] + 1]]
	print("look take %s, %d ticks,%s, hits at %s" % [stage.take.id, stage.take.length, beats, stage.take.marks])
	var saved: int = 0
	var moments: PackedStringArray = opt["at"].split(",")
	for m: String in moments:
		RenderingServer.render_loop_enabled = false
		stage.seek(int(m))
		if opt["solo"] == "1":
			for rig: Node in stage.partner.get_children():
				if rig is Node3D:
					(rig as Node3D).visible = false
		var at: Vector3 = stage.fighter.global_position if stage.fighter.is_inside_tree() else Vector3.ZERO
		var ahead := Vector3(stage.axis.x, 0.0, stage.axis.y)
		var focus: Vector3 = Vector3(at.x, 0.0, at.z) + ahead * float(opt["x"]) + Vector3(0, float(opt["y"]), float(opt["z"]))
		var flat: Vector3 = Vector3(0, 0, 1).rotated(Vector3.UP, deg_to_rad(float(opt["turn"])) * ahead.x)
		var tilt: float = deg_to_rad(float(opt["tilt"]))
		cam.look_at_from_position(focus + (flat * cos(tilt) + Vector3.UP * sin(tilt)) * float(opt["distance"]), focus)
		cam.rotate_object_local(Vector3.BACK, deg_to_rad(float(opt["roll"])))
		await process_frame
		RenderingServer.render_loop_enabled = true
		for i: int in 3:
			await process_frame
		await RenderingServer.frame_post_draw
		var path: String = out if moments.size() == 1 else "%s_%04d.png" % [out.get_basename(), int(m)]
		if root.get_texture().get_image().save_png(path) == OK:
			saved += 1
			print("look ", path, " beat ", stage.beat())
	quit(0 if saved == moments.size() else 1)
