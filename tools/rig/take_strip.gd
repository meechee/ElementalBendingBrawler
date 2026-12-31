extends SceneTree
## One take of the move viewer on one sheet: the real move, drawing by
## drawing, over a floor with a line every half metre, so that a foot that
## slides, a body that pops and a pose that freezes can all be seen.
##
##   godot --path . --fixed-fps 60 -s tools/rig/take_strip.gd -- --window=640x360 out.png key=value ...
## trade=earth take=heavy    a take of the move viewer (take=list prints them)
## from=0 to=-1 every=3      ticks
## cell=300x330 cols=8       the size of one picture, and how many stand in a row
## yaw=60 tilt=8             the way the camera looks, 0 from in front, 90 from the fighter's left
## size=2.3 y=0.95           metres a picture covers, and the height of its middle
## follow=1                  the camera goes along with the fighter; 0 leaves it where the take began
## effects=1 partner=0       show what the move throws up, and who it hits
## ahead=0                   metres in front of the fighter that the picture is centred on
## health=2                  how much the fighter has left: a blow taken can be the last one
## black=1                   bare outlines

const ToolWindow := preload("res://tools/tool_window.gd")
const StripSheet := preload("res://tools/rig/strip_sheet.gd")


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	await ToolWindow.open(self, args)
	args = Array(args).filter(func(a: String) -> bool: return not a.begins_with("--"))
	var opt: Dictionary[String, String] = {"trade": "earth", "take": "heavy", "from": "0", "to": "-1", "every": "3", "cell": "300x330", "cols": "8", "yaw": "60", "tilt": "8",
		"size": "2.3", "y": "0.95", "follow": "1", "effects": "0", "partner": "0", "black": "0", "seat": "0", "ahead": "0", "health": "0"}
	for a: String in args:
		if a.contains("="):
			opt[a.get_slice("=", 0)] = a.get_slice("=", 1)
	var stage := MoveStage.new()
	stage.seat = int(opt["seat"])
	root.add_child(stage)
	stage.build(StringName(opt["trade"]))
	stage.playing = false
	if opt["take"] == "list":
		print(", ".join(stage.takes.map(func(t: MoveTake) -> String: return "%s(%d)" % [t.id, t.length])))
		quit()
		return
	stage.yard.visible = false
	for sun: Node in stage.yard.find_children("*", "Light3D", true, false):
		(sun as Light3D).visible = false
	# The arena's own cover hangs in the world, not in the arena.
	for piece: Node in stage.world.find_children("*", "", true, false):
		if piece is Cover:
			(piece as Cover).visible = false
	var cell := Vector2i(int(opt["cell"].get_slice("x", 0)), int(opt["cell"].get_slice("x", 1)))
	var view: StripSheet = StripSheet.new()
	root.add_child(view)
	view.open(root.find_world_3d(), cell, float(opt["size"]), opt["black"] == "1")
	root.disable_3d = true
	stage.set_camera(view.cam)
	var take: MoveTake = stage.take_named(StringName(opt["take"]))
	if take == null:
		push_error("no take %s" % opt["take"])
		quit(1)
		return
	if float(opt["health"]) > 0.0:
		take.health = float(opt["health"])
	stage.select(take)
	if opt["black"] == "1":
		var flat := StandardMaterial3D.new()
		flat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		flat.albedo_color = Color.BLACK
		for mesh: Node in stage.fighter.find_children("*", "MeshInstance3D", true, false):
			(mesh as MeshInstance3D).material_override = flat
	stage.partner.visible = opt["partner"] == "1"
	for body: Node in stage.partner.find_children("Body", "", true, false):
		(body as Node3D).visible = opt["partner"] == "1"
	stage.fx.visible = opt["effects"] == "1"
	stage.vfx.visible = opt["effects"] == "1"
	var last: int = take.length if int(opt["to"]) < 0 else mini(int(opt["to"]), take.length)
	var ticks := PackedInt32Array()
	for t: int in range(int(opt["from"]), last + 1, int(opt["every"])):
		ticks.append(t)
	var ahead := Vector3(stage.axis.x, 0, stage.axis.y)
	var start: Vector3 = Vector3.INF
	RenderingServer.render_loop_enabled = false
	for t: int in ticks:
		stage.seek(t)
		if start == Vector3.INF:
			start = stage.fighter.pos
		var middle: Vector3 = (stage.fighter.pos if opt["follow"] == "1" else start) * Vector3(1, 0, 1) + Vector3(0, float(opt["y"]), 0) + ahead * float(opt["ahead"])
		view.look(middle, ahead, float(opt["yaw"]), float(opt["tilt"]))
		await view.shoot("%d %s" % [t, ["", "gather", "strike", "settle"][take.beats[t] + 1]])
	view.finish(args[0], int(opt["cols"]))
	print("strip %s: %d drawings, %d ticks, hits at %s" % [args[0], ticks.size(), take.length, take.marks])
	quit()
