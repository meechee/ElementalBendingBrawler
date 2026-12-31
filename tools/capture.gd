extends SceneTree
## Runs a six-bot brawl with real rendering and saves screenshots. Needs a
## real or software graphics driver: headless mode draws nothing.
##
##   godot --path . --fixed-fps 60 -s tools/capture.gd -- <out_dir> [follow] [tier=<id>]
##
## Saves <out_dir>/<view>_<width>x<height>_<tick>.png at a few moments.

const SHOTS: Array[int] = [200, 330, 480, 700]


func _initialize() -> void:
	# The root window is not in the tree until the first frame.
	await process_frame
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var out_dir: String = args[0] if args.size() > 0 else "tests/visual/out"
	var follow: bool = args.has("follow")
	var tier: GraphicsTier = GraphicsSettings.tier(&"medium")
	for a: String in args:
		if a.begins_with("tier="):
			tier = GraphicsSettings.tier(StringName(a.trim_prefix("tier=")))
	DirAccess.make_dir_recursive_absolute(out_dir)

	var cfg: MatchConfig = MatchConfig.free_for_all(
		[&"earth", &"water", &"air", &"fire", &"earth", &"fire"], &"bot")
	cfg.seed_value = 11
	for i: int in cfg.combatants.size():
		cfg.combatants[i].look = LookRecord.randomised(500 + i * 13)
	var scene := MatchScene.new()
	root.add_child(scene)
	var problems: PackedStringArray = scene.start(cfg, tier)
	if not problems.is_empty():
		print("CAPTURE FAILED: ", problems)
		quit(1)
		return
	# Let the loading curtain lift, as it does in play.
	while scene.is_loading():
		await process_frame
	if follow:
		scene.camera.queue_free()
		var cam := FollowCamera.new()
		scene.add_child(cam)
		cam.follow(scene.world.fighters[0], scene.world)
		cam.current = true
		scene.vfx.camera = cam
	# Step the simulation by hand between shots, so no time goes on drawing
	# frames nobody keeps. Only the few frames before each shot are waited on.
	scene.brawl.auto_step = false
	var view: String = "follow" if follow else "overview"
	var saved: int = 0
	for shot: int in SHOTS:
		while scene.world.tick < shot:
			scene.brawl.step()
		for i: int in 4:
			await process_frame
		await RenderingServer.frame_post_draw
		var image: Image = root.get_texture().get_image()
		var path: String = "%s/%s_%dx%d_%d.png" % [out_dir, view, image.get_width(), image.get_height(), shot]
		if image.save_png(path) == OK:
			saved += 1
			print("saved ", path)
	print("CAPTURE_RESULT saved=%d expected=%d adapter=%s" % [saved, SHOTS.size(), RenderingServer.get_video_adapter_name()])
	quit(0 if saved == SHOTS.size() else 1)
