extends SceneTree
## Pictures of the arena from places a player's camera really goes: empty, or
## with `fighters` for a duel standing on its marks.
##
##   godot --path . --fixed-fps 60 -s tools/arena_shots.gd -- <out_dir> [tier=<id>] [only=<name>[,<name>]] [fighters] [--window=<W>x<H>]

const ToolWindow := preload("res://tools/tool_window.gd")

## name: [where the fighter stands, which way they look (degrees), eye,
## field of view]. With no eye it is the third-person camera: 4.8 m behind, 0.7 m right, 2.8 m up.
const VIEWS: Dictionary[String, Array] = {
	"start": [Vector2(0, 13.5), 180.0],
	"duel": [Vector2(1.5, 7.0), 190.0],
	"middle": [Vector2(-2.6, 1.5), 235.0],
	"far_start": [Vector2(0, -13.5), 0.0],
	"shade": [Vector2(-10.0, 1.0), 275.0],
	"bowl": [Vector2(12.0, -3.0), 92.0],
	"picture": [Vector2(0, 10.0), 180.0, Vector3(0.0, 6.4, 17.4), 70.0],
	"rim": [Vector2(-3.0, 14.5), 140.0],
	"gate": [Vector2(1.0, -11.5), 182.0],
}


func _initialize() -> void:
	await process_frame
	var args: PackedStringArray = OS.get_cmdline_user_args()
	await ToolWindow.open(self, args)
	var tier: GraphicsTier = GraphicsSettings.tier(&"medium")
	var only: PackedStringArray = []
	for a: String in args:
		if a.begins_with("tier="):
			tier = GraphicsSettings.tier(StringName(a.trim_prefix("tier=")))
		elif a.begins_with("only="):
			only = a.trim_prefix("only=").split(",")
	DirAccess.make_dir_recursive_absolute(args[0])
	GraphicsSettings.apply(tier, root)
	var arena: Arena
	if args.has("fighters"):
		# A duel on its marks: two standing fighters, to judge how they read.
		var scene := MatchScene.new()
		root.add_child(scene)
		scene.start(MatchConfig.free_for_all([&"earth", &"water"], &"bot"), tier, false, false)
		scene.brawl.auto_step = false
		arena = scene.arena
	else:
		var world := SimWorld.new()
		root.add_child(world)
		arena = Quarrelstone.new()
		root.add_child(arena)
		arena.build(world, true)
	GraphicsSettings.apply_to_sun(arena.get_node(^"Sun") as DirectionalLight3D, 48.0)
	var cam := Camera3D.new()
	cam.fov = 62.0
	cam.far = 400.0
	root.add_child(cam)
	cam.current = true
	var saved: int = 0
	var wanted: int = 0
	for view: String in VIEWS:
		if not only.is_empty() and view not in only:
			continue
		wanted += 1
		var v: Array = VIEWS[view]
		var a: float = deg_to_rad(v[1])
		var ahead := Vector3(sin(a), 0, cos(a))
		var stand := Vector3(v[0].x, 0, v[0].y)
		var eye: Vector3 = stand - ahead * 4.8 + ahead.cross(Vector3.UP) * 0.7 + Vector3.UP * 2.8
		var flat := Vector2(eye.x, eye.z).limit_length(17.6)
		cam.look_at_from_position(Vector3(flat.x, eye.y, flat.y), stand + ahead * 3.9 + Vector3.UP * 0.65)
		cam.fov = 62.0
		if v.size() > 2:  # the place the arena's own picture was drawn from
			cam.fov = v[3]
			cam.look_at_from_position(v[2], Vector3(0, 0.6, 0))
		for i: int in 3:
			await process_frame
		await RenderingServer.frame_post_draw
		var image: Image = root.get_texture().get_image()
		var path: String = "%s/%s.png" % [args[0], view]
		if image.save_png(path) == OK:
			saved += 1
	print("ARENA_SHOTS_RESULT saved=%d expected=%d draws=%d triangles=%d" % [saved, wanted,
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
	quit(0 if saved == wanted and wanted > 0 else 1)
