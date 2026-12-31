extends SceneTree
## Renders close views of the places where rendering faults show first:
## shadow edges on wall faces, the line where cover meets the floor, and the
## brazier's light on nearby stone. For looking at by eye, on a real GPU or a
## software driver.
##
##   godot --path . -s tools/closeups.gd -- <out_dir> [tier=<id>] [only=<name>] [--window=<W>x<H>]
##
## The window is 1920x1080 unless --window= says otherwise.

const ToolWindow := preload("res://tools/tool_window.gd")

const VIEWS: Dictionary[String, Array] = {
	# name: [eye, look-at, vertical field of view]
	"wall_end": [Vector3(4.6, 1.3, 13.0), Vector3(2.0, 0.6, 10.5), 50.0],
	"wall_face": [Vector3(-1.5, 1.3, 14.2), Vector3(0.0, 0.6, 10.9), 55.0],
	"wall_foot": [Vector3(2.6, 0.9, 7.6), Vector3(0.6, 0.25, 10.1), 45.0],
	"cistern_graze": [Vector3(7.7, 2.0, 9.2), Vector3(14.2, 2.4, 11.1), 60.0],
	"cistern_far": [Vector3(0.0, 2.2, 6.0), Vector3(-13.8, 2.6, -11.6), 55.0],
	"pillar_foot": [Vector3(6.4, 1.1, 9.2), Vector3(3.75, 0.5, 6.5), 45.0],
	"pillar_whole": [Vector3(8.6, 1.7, 11.5), Vector3(3.75, 1.8, 6.5), 55.0],
	"boulder_whole": [Vector3(10.6, 1.5, 3.2), Vector3(7.5, 0.8, 0.0), 50.0],
	"plinth_foot": [Vector3(2.8, 0.9, -2.6), Vector3(0.0, 0.4, 0.0), 45.0],
	"brazier_glow": [Vector3(5.5, 3.2, 5.5), Vector3(0.0, 0.3, 0.0), 50.0],
	"fighter_feet": [Vector3(2.2, 0.9, 15.6), Vector3(0.0, 0.5, 13.5), 45.0],
}


func _initialize() -> void:
	await process_frame
	var args: PackedStringArray = OS.get_cmdline_user_args()
	await ToolWindow.open(self, args)
	var out_dir: String = args[0] if args.size() > 0 else "tests/visual/out"
	var tier: GraphicsTier = GraphicsSettings.tier(&"ultra")
	var only: String = ""
	for a: String in args:
		if a.begins_with("tier="):
			tier = GraphicsSettings.tier(StringName(a.trim_prefix("tier=")))
		elif a.begins_with("only="):
			only = a.trim_prefix("only=")
	DirAccess.make_dir_recursive_absolute(out_dir)
	var cfg: MatchConfig = MatchConfig.free_for_all(
		[&"earth", &"water", &"air", &"fire", &"earth", &"fire"], &"bot")
	cfg.seed_value = 11
	for i: int in cfg.combatants.size():
		cfg.combatants[i].look = LookRecord.randomised(500 + i * 13)
	var scene := MatchScene.new()
	root.add_child(scene)
	var problems: PackedStringArray = scene.start(cfg, tier, false, false)
	if not problems.is_empty():
		print("CLOSEUPS FAILED: ", problems)
		quit(1)
		return
	scene.brawl.auto_step = false
	for i: int in 20:
		scene.brawl.step()
	var cam := Camera3D.new()
	cam.far = 400.0
	scene.add_child(cam)
	cam.current = true
	var saved: int = 0
	var wanted: int = 0
	for view: String in VIEWS:
		if only != "" and view != only:
			continue
		wanted += 1
		var v: Array = VIEWS[view]
		cam.fov = v[2]
		cam.look_at_from_position(v[0], v[1])
		for i: int in 4:
			await process_frame
		await RenderingServer.frame_post_draw
		var image: Image = root.get_texture().get_image()
		var path: String = "%s/close_%s_%s_%dx%d.png" % [out_dir, view, tier.id, image.get_width(), image.get_height()]
		if image.save_png(path) == OK:
			saved += 1
			print("saved ", path)
	print("CLOSEUPS_RESULT saved=%d expected=%d adapter=%s" % [saved, wanted, RenderingServer.get_video_adapter_name()])
	quit(0 if saved == wanted and wanted > 0 else 1)
