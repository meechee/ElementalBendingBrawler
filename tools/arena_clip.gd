extends SceneTree
## A moving picture of the empty arena: water, canvas, crowd, flame and mills
## on their own clock. Saves one numbered picture for each frame, so the clip
## is smooth however slowly the machine draws. Join them with ffmpeg.
##
##   godot --path . --fixed-fps 24 -s tools/arena_clip.gd -- <out_dir> shot=<name> [frames=<first few>] [tier=<id>] [--window=<W>x<H>]

const ToolWindow := preload("res://tools/tool_window.gd")

## name: [seconds, eye from, eye to, look from, look to, field of view]
const SHOTS: Dictionary[String, Array] = {
	"push": [4.0, Vector3(1.6, 2.9, 17.2), Vector3(-1.2, 2.5, 12.6), Vector3(0, 2.6, 0), Vector3(-0.6, 2.2, 0), 62.0],
	"sluice": [3.0, Vector3(9.2, 1.5, 4.2), Vector3(10.6, 1.3, 2.8), Vector3(18.0, 2.2, 0), Vector3(17.6, 1.9, 0), 55.0],
	"crowd": [4.0, Vector3(4.0, 1.9, 4.6), Vector3(5.2, 1.9, 3.6), Vector3(16.6, 7.2, 13.0), Vector3(18.4, 7.4, 9.0), 40.0],
}


func _initialize() -> void:
	await process_frame
	var args: PackedStringArray = OS.get_cmdline_user_args()
	await ToolWindow.open(self, args)
	var tier: GraphicsTier = GraphicsSettings.tier(&"ultra")
	var shot: String = "push"
	var few: int = 0
	for a: String in args:
		if a.begins_with("tier="):
			tier = GraphicsSettings.tier(StringName(a.trim_prefix("tier=")))
		elif a.begins_with("shot="):
			shot = a.trim_prefix("shot=")
		elif a.begins_with("frames="):
			few = int(a.trim_prefix("frames="))
	DirAccess.make_dir_recursive_absolute(args[0])
	GraphicsSettings.apply(tier, root)
	var world := SimWorld.new()
	root.add_child(world)
	var arena := Quarrelstone.new()
	root.add_child(arena)
	arena.build(world, true)
	GraphicsSettings.apply_to_sun(arena.get_node(^"Sun") as DirectionalLight3D, 48.0)
	var cam := Camera3D.new()
	cam.far = 400.0
	root.add_child(cam)
	cam.current = true
	var s: Array = SHOTS[shot]
	cam.fov = s[5]
	var whole: int = int(s[0] * 24.0)
	var frames: int = whole if few == 0 else mini(few, whole)
	var saved: int = 0
	for i: int in frames:
		var t: float = smoothstep(0.0, 1.0, float(i) / whole)
		cam.look_at_from_position((s[1] as Vector3).lerp(s[2], t), (s[3] as Vector3).lerp(s[4], t))
		if shot == "crowd" and i == 26:
			# What a knockout does to the stands.
			for n: Node in arena.find_children("*", "", true, false):
				if n is ArenaLife:
					(n as ArenaLife).cheer = 1.0
		await RenderingServer.frame_post_draw
		if root.get_texture().get_image().save_jpg("%s/%s_%03d.jpg" % [args[0], shot, i], 0.95) == OK:
			saved += 1
	# Quitting straight out of a finished frame can leave software Vulkan stuck.
	for i: int in 3:
		await process_frame
	print("ARENA_CLIP_RESULT shot=%s saved=%d expected=%d" % [shot, saved, frames])
	quit(0 if saved == frames else 1)
