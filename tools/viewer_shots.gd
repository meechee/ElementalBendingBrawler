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
##
## slow=3 films at a third of the speed and still sixty pictures a second:
## three pictures from each tick to the next, with the bodies part of the way,
## as the viewer shows slow motion. The files are then numbered from 0.
##
## For the sound of a take, tick for tick, sound=<speed> plays it once at that
## speed (1 is full speed) and saves no pictures. Run it like this:
##   godot --path . --windowed --resolution 64x64 --fixed-fps 60 --write-movie <dir>/m.avi \
##       -s tools/viewer_shots.gd -- <dir> take=heavy sound=1
##   ffmpeg -i <dir>/m.avi -vn <dir>/m.wav
## The lines SOUND say at which frame the take begins and at which the file
## ends, 800 samples to a frame. Count back from the end.


func _initialize() -> void:
	await process_frame
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var out_dir: String = args[0] if args.size() > 0 else "build/shots/viewer"
	var opt: Dictionary[String, String] = {"trade": "earth", "take": "heavy", "every": "5", "view": "side",
		"from": "0", "to": "-1", "tier": "medium", "turn": "", "tilt": "", "distance": "", "solo": "",
		"seat": "0", "partner": "-1", "drawings": str(FighterRig.drawings), "slow": "1",
		"seed": "1"}
	for a: String in args:
		var eq: int = a.find("=")
		if eq > 0:
			opt[a.substr(0, eq)] = a.substr(eq + 1)
	GraphicsSettings.apply(GraphicsSettings.tier(StringName(opt["tier"])), root)
	FighterRig.drawings = int(opt["drawings"])
	# The same stones and the same dust every time, so that a part of a take
	# can be filmed again and fits the rest.
	seed(int(opt["seed"]))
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
	var slow: int = maxi(int(opt["slow"]), 1)
	if slow > 1:
		every = 1
		# Fires, banners and the crowd are slow with the fighter. The stage
		# itself would show the bodies on the tick in every picture.
		Engine.time_scale = 1.0 / slow
		stage.speed = 1.0 / slow
		stage.set_process(false)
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
		if opt.has("sound"):
			await _listen(stage, cam, base_distance, at, last, float(opt["sound"]))
			continue
		print("take %s length=%d" % [t.id, t.length])
		while at <= last:
			var first: bool = at == int(opt["from"])
			# Nothing is drawn while the take plays up to the picture. This
			# relies on --fixed-fps and would have to go if the game ever
			# used GPU particles.
			RenderingServer.render_loop_enabled = false
			stage.seek(at)
			for bit: int in range(slow - 1 if first else 0, slow):
				wanted += 1
				if slow > 1:
					Stepped.part_override = (bit + 1.0) / slow
				cam.want_focus = stage.fighter.pos if as_player else MoveViewer.focus_of(stage)
				var wanted_distance: float = MoveViewer.distance_for(stage, cam, base_distance)
				if first:
					cam.snap()
					cam.distance = MoveViewer.distance_for(stage, cam, base_distance)
					cam.snap()
				else:
					var passed: float = every / 60.0 / slow
					cam.distance = lerpf(cam.distance, wanted_distance, clampf(passed * 5.0, 0.0, 1.0))
					cam.advance(passed)
				# One engine frame for each tick, so that the crowd, the banners and
				# the fires move at their own speed too.
				for i: int in every - 1:
					await process_frame
				RenderingServer.render_loop_enabled = true
				# The first picture waits for shaders and shadows to be ready, and
				# for the shakes of effects that were already under way.
				if first:
					for i: int in 4:
						await process_frame
					cam.snap()
				await RenderingServer.frame_post_draw
				var image: Image = root.get_texture().get_image()
				var number: int = at if slow == 1 else (at - int(opt["from"]) - 1) * slow + bit + 1
				if image.save_png("%s/%s_%04d.png" % [dir, t.id, number]) == OK:
					saved += 1
			at += every
	if opt.has("sound"):
		print("SOUND ends %d" % Engine.get_process_frames())
		quit()
		return
	print("VIEWER_SHOTS_RESULT saved=%d expected=%d adapter=%s" % [saved, wanted, RenderingServer.get_video_adapter_name()])
	quit(0 if saved == wanted and wanted > 0 else 1)


## Play the ticks `from` to `last` for the ear, an engine frame to a sixtieth
## of a second, with the camera where the pictures have it.
func _listen(stage: MoveStage, cam: OrbitCamera, base: float, from: int, last: int, speed: float) -> void:
	RenderingServer.render_loop_enabled = false
	stage.seek(from)
	cam.want_focus = MoveViewer.focus_of(stage)
	cam.distance = MoveViewer.distance_for(stage, cam, base)
	cam.snap()
	for i: int in 30:
		await process_frame
	stage.sound.pace = speed
	print("SOUND %s begins %d" % [stage.take.id, Engine.get_process_frames()])
	var due: float = 0.0
	while stage.tick < last:
		due += speed
		if due >= 1.0:
			due -= 1.0
			stage.advance(1)
		cam.want_focus = MoveViewer.focus_of(stage)
		cam.distance = lerpf(cam.distance, MoveViewer.distance_for(stage, cam, base), 5.0 / 60.0)
		cam.advance(1.0 / 60.0)
		await process_frame
	# Let the last of it die away.
	for i: int in 120:
		await process_frame
