extends SceneTree
## Plays a few button presses by one fighter against another who stands
## still, and saves every few ticks of it in one sheet of pictures, as the
## player sees it. For looking at how an effect moves and how moves join up.
##
##   godot --path . --fixed-fps 60 -s tools/move_strip.gd -- <out.jpg> trade=water press=light@0,light@12,heavy@30
##         [from=0] [to=60] [every=3] [gap=4] [cols=4] [view=player|side|near] [them=earth] [walk=x,y] [stand=x,y] [aim=x,y] [theirs=light@4] [hold=guard@10-40] [--window=640x360]
##
## Presses are "<button>@<tick>", ticks counted from the first picture's 0.
## `theirs` are the other fighter's presses; `hold` keeps one button down.

const ToolWindow := preload("res://tools/tool_window.gd")
const BUTTONS: Dictionary[String, int] = {
	"light": InputRecord.LIGHT, "heavy": InputRecord.HEAVY, "ranged": InputRecord.RANGED,
	"signature": InputRecord.SIGNATURE, "mobility": InputRecord.MOBILITY, "guard": InputRecord.GUARD,
}
## Where they start and which way they face: `stand` and `aim`.
var stand := Vector2(-2.5, 3.2)
var aim := Vector2(1, 0)


func _initialize() -> void:
	await process_frame
	var args: PackedStringArray = OS.get_cmdline_user_args()
	await ToolWindow.open(self, args)
	var o: Dictionary[String, String] = {"trade": "water", "them": "earth", "press": "light@0", "theirs": "", "from": "0", "to": "60",
		"every": "3", "gap": "4", "cols": "4", "view": "player", "walk": "0,0", "hold": "", "tier": "medium"}
	for a: String in args:
		if a.contains("=") and not a.begins_with("--"):
			o[a.get_slice("=", 0)] = a.get_slice("=", 1)
	if o.has("stand"):
		stand = Vector2(float(o["stand"].get_slice(",", 0)), float(o["stand"].get_slice(",", 1)))
	if o.has("aim"):
		aim = Vector2(float(o["aim"].get_slice(",", 0)), float(o["aim"].get_slice(",", 1))).normalized()
	var cfg: MatchConfig = MatchConfig.free_for_all([StringName(o["trade"]), StringName(o["them"])], &"none")
	cfg.seed_value = 5
	var hand := ScriptedInputSource.new()
	var other := ScriptedInputSource.new()
	cfg.combatants[0].input_source = hand
	cfg.combatants[1].input_source = other
	SeatLooks.dress(cfg)
	var scene := MatchScene.new()
	root.add_child(scene)
	var problems: PackedStringArray = scene.start(cfg, GraphicsSettings.tier(StringName(o["tier"])), false, false)
	if not problems.is_empty():
		print("STRIP FAILED: ", problems)
		quit(1)
		return
	scene.brawl.auto_step = false
	while scene.brawl.phase != BrawlMatch.Phase.FIGHT:
		scene.brawl.step()
	var me: Fighter = scene.world.fighters[0]
	var them: Fighter = scene.world.fighters[1]
	me.reset_for_round(stand, aim)
	them.reset_for_round(stand + aim * float(o["gap"]), -aim)
	me.focus = Fighter.MAX_FOCUS
	hand.held.aim = aim
	other.held.aim = -aim
	scene.camera.queue_free()
	var cam: Camera3D
	if o["view"] == "side":
		cam = Camera3D.new()
		cam.fov = 40.0
		scene.add_child(cam)
		var middle: Vector2 = stand + aim * float(o["gap"]) * 0.5
		var off: float = 5.5 + float(o["gap"]) * 0.55
		cam.position = Vector3(middle.x, 1.9, middle.y + off)
		cam.look_at(Vector3(middle.x, 1.15, middle.y))
	elif o["view"] == "near":
		# From in front and to one side, close enough to see how it is drawn.
		cam = Camera3D.new()
		cam.fov = 46.0
		scene.add_child(cam)
	else:
		var follow := FollowCamera.new()
		scene.add_child(follow)
		follow.follow(me, scene.world)
		cam = follow
	cam.current = true
	scene.vfx.camera = cam
	RenderingServer.render_loop_enabled = false
	var presses: Array[Array] = _presses(o["press"])
	var theirs: Array[Array] = _presses(o["theirs"])
	var held: Array[int] = [0, 0, 0]
	if o["hold"] != "":
		var span: String = o["hold"].get_slice("@", 1)
		held = [BUTTONS[o["hold"].get_slice("@", 0)], int(span.get_slice("-", 0)), int(span.get_slice("-", 1))]
	var walk := Vector2(float(o["walk"].get_slice(",", 0)), float(o["walk"].get_slice(",", 1)))
	var first: int = int(o["from"])
	var last: int = int(o["to"])
	var every: int = maxi(1, int(o["every"]))
	var pictures: Array[Image] = []
	for tick: int in range(-30, last + 1):
		hand.held.move = walk if tick >= -14 else Vector2.ZERO
		if tick >= 0:
			hand.held.aim = (them.pos2() - me.pos2()).normalized()
		for p: Array in presses:
			if tick == p[1]:
				hand.tap(p[0])
		hand.held.buttons = held[0] if tick >= held[1] and tick <= held[2] else 0
		for p: Array in theirs:
			if tick == p[1]:
				other.tap(p[0])
		scene.brawl.step()
		var shown: bool = tick >= first and (tick - first) % every == 0
		if o["view"] == "near":
			cam.position = Vector3(me.pos.x + 1.9, 1.55, me.pos.z + 3.3)
			cam.look_at(Vector3(me.pos.x + 0.5, 1.05, me.pos.z))
		if shown:
			RenderingServer.render_loop_enabled = true
		await physics_frame
		await process_frame
		if shown:
			await RenderingServer.frame_post_draw
			pictures.append(root.get_texture().get_image())
			RenderingServer.render_loop_enabled = false
	_save(pictures, int(o["cols"]), args[0])
	print("STRIP_RESULT pictures=%d dealt=%.1f" % [pictures.size(), them.max_health - them.health])
	quit(0)


func _presses(text: String) -> Array[Array]:
	var out: Array[Array] = []
	for part: String in text.split(",", false):
		out.append([BUTTONS[part.get_slice("@", 0)], int(part.get_slice("@", 1))])
	return out


func _save(pictures: Array[Image], cols: int, path: String) -> void:
	if pictures.is_empty():
		return
	var size: Vector2i = pictures[0].get_size()
	var rows: int = ceili(float(pictures.size()) / cols)
	var sheet: Image = Image.create_empty(size.x * cols, size.y * rows, false, Image.FORMAT_RGB8)
	for i: int in pictures.size():
		pictures[i].convert(Image.FORMAT_RGB8)
		sheet.blit_rect(pictures[i], Rect2i(Vector2i.ZERO, size), Vector2i(i % cols, i / cols) * size)
	sheet.save_jpg(path, 0.9)
