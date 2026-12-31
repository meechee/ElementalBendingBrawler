extends SceneTree
## Renders takes from the move viewer's stage: one picture every few ticks,
## for checking a move by eye and for making clips. Needs a real or software
## graphics driver.
##
##   godot --path . --windowed --resolution 1920x1080 --fixed-fps 60 -s tools/viewer_shots.gd -- \
##       <out_dir> [trade=earth] [take=heavy] [every=5] [view=side] [from=0] [to=-1] [tier=medium]
##       [turn=] [tilt=] [distance=] [solo=1] [seat=0] [partner=1] [drawings=0]
##
## view=game is the player's own camera, behind the fighter's shoulder; try
## other places for it with behind= shoulder= pitch= lift= look_ahead=
## look_height= and fov=.
## partner=1 dresses the partner as a mirror match would, seat=1 the fighter.
## drawings=12 holds each pose as a drawn film does; 0 moves smoothly.
## take=all renders every take, each into its own folder. Files are
## <take>_<tick>.png, so ffmpeg can turn a folder into a clip.


func _initialize() -> void:
	await process_frame
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var out_dir: String = args[0] if args.size() > 0 else "build/shots/viewer"
	var opt: Dictionary[String, String] = {"trade": "earth", "take": "heavy", "every": "5", "view": "side",
		"from": "0", "to": "-1", "tier": "medium", "turn": "", "tilt": "", "distance": "", "solo": "",
		"seat": "0", "partner": "-1", "drawings": str(FighterRig.drawings)}
	for a: String in args:
		var eq: int = a.find("=")
		if eq > 0:
			opt[a.substr(0, eq)] = a.substr(eq + 1)
	GraphicsSettings.apply(GraphicsSettings.tier(StringName(opt["tier"])), root)
	FighterRig.drawings = int(opt["drawings"])
	var stage := MoveStage.new()
	stage.seat = int(opt["seat"])
	stage.partner_seat = int(opt["partner"])
	root.add_child(stage)
	stage.build(StringName(opt["trade"]))
	stage.playing = false
	var as_player: bool = opt["view"] == "game"
	var cam: OrbitCamera = GameView.new() if as_player else OrbitCamera.new()
	stage.add_child(cam)
	if as_player:
		(cam as GameView).fighter = stage.fighter
		for number: String in ["behind", "shoulder", "pitch", "lift", "look_ahead", "look_height", "fov"]:
			if opt.has(number):
				cam.set(number, float(opt[number]))
	cam.view(StringName(opt["view"]))
	if opt["turn"] != "":
		cam.turn = float(opt["turn"])
	if opt["tilt"] != "":
		cam.tilt = float(opt["tilt"])
	if opt["distance"] != "":
		cam.distance = float(opt["distance"])
	cam.current = true
	# The camera is moved by hand here, once a picture, so a clip made from
	# the pictures follows the fight the way the viewer does.
	cam.set_process(false)
	var base_distance: float = cam.distance
	var every: int = maxi(int(opt["every"]), 1)
	stage.set_camera(cam)
	var saved: int = 0
	var wanted: int = 0
	for t: MoveTake in stage.takes:
		if opt["take"] != "all" and String(t.id) != opt["take"]:
			continue
		var dir: String = out_dir if opt["take"] != "all" else out_dir + "/" + String(t.id)
		DirAccess.make_dir_recursive_absolute(dir)
		stage.select(t)
		if opt["solo"] != "":
			# Keep the camera on the fighter alone, for close looks at a face.
			t.solo = opt["solo"] == "1"
		var last: int = t.length if int(opt["to"]) < 0 else mini(int(opt["to"]), t.length)
		var at: int = int(opt["from"])
		print("take %s length=%d" % [t.id, t.length])
		while at <= last:
			wanted += 1
			# Nothing is drawn while the take plays up to the picture. This
			# relies on --fixed-fps and would have to go if the game ever
			# used GPU particles.
			RenderingServer.render_loop_enabled = false
			stage.seek(at)
			cam.want_focus = stage.fighter.pos if as_player else MoveViewer.focus_of(stage)
			var wanted_distance: float = MoveViewer.distance_for(stage, cam, base_distance)
			if at == int(opt["from"]):
				cam.snap()
				cam.distance = MoveViewer.distance_for(stage, cam, base_distance)
				cam.snap()
			else:
				cam.distance = lerpf(cam.distance, wanted_distance, clampf(every / 60.0 * 5.0, 0.0, 1.0))
				cam.advance(every / 60.0)
			# One engine frame for each tick, so that the crowd, the banners and
			# the fires move at their own speed too.
			for i: int in every - 1:
				await process_frame
			RenderingServer.render_loop_enabled = true
			# The first picture waits for shaders and shadows to be ready.
			for i: int in (4 if saved == 0 else 0):
				await process_frame
			await RenderingServer.frame_post_draw
			var image: Image = root.get_texture().get_image()
			if image.save_png("%s/%s_%04d.png" % [dir, t.id, at]) == OK:
				saved += 1
			at += every
	print("VIEWER_SHOTS_RESULT saved=%d expected=%d adapter=%s" % [saved, wanted, RenderingServer.get_video_adapter_name()])
	quit(0 if saved == wanted and wanted > 0 else 1)

