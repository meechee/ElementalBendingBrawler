extends SceneTree
## Renders every trade's attacks from the player's camera, on the drawing
## where the element is on screen. One picture per trade and button, for
## checking by eye that each button shows its own element. Each move is
## then played out, and a move that does no damage fails the run. Needs a
## real or software graphics driver.
##
##   godot --path . --fixed-fps 60 -s tools/move_shots.gd -- <out_dir> [tier=<id>] [only=<element>] [slot=<slot>] [--window=<W>x<H>]
##
## The window is 1920x1080 unless --window= says otherwise.

## slot: [button]
## Where the attacker stands and which way it attacks.
const STAND := Vector2(-2.5, 3.2)
const AIM := Vector2(1, 0)
const SHOTS: Dictionary[StringName, Array] = {
	&"light": [InputRecord.LIGHT],
	&"heavy": [InputRecord.HEAVY],
	&"ranged": [InputRecord.RANGED],
	&"signature": [InputRecord.SIGNATURE],
}


const ToolWindow := preload("res://tools/tool_window.gd")

func _initialize() -> void:
	await process_frame
	var args: PackedStringArray = OS.get_cmdline_user_args()
	await ToolWindow.open(self, args)
	var out_dir: String = args[0] if args.size() > 0 else "tests/visual/out"
	var tier: GraphicsTier = GraphicsSettings.tier(&"medium")
	var only: String = ""
	var only_slot: String = ""
	for a: String in args:
		if a.begins_with("tier="):
			tier = GraphicsSettings.tier(StringName(a.trim_prefix("tier=")))
		elif a.begins_with("only="):
			only = a.trim_prefix("only=")
		elif a.begins_with("slot="):
			only_slot = a.trim_prefix("slot=")
	DirAccess.make_dir_recursive_absolute(out_dir)
	var saved: int = 0
	var wanted: int = 0
	for id: StringName in ElementRegistry.ids():
		if only != "" and String(id) != only:
			continue
		for slot: StringName in SHOTS:
			if only_slot != "" and String(slot) != only_slot:
				continue
			wanted += 1
			if await _shoot(id, slot, tier, out_dir):
				saved += 1
	print("MOVE_SHOTS_RESULT saved=%d expected=%d adapter=%s" % [saved, wanted, RenderingServer.get_video_adapter_name()])
	quit(0 if saved == wanted and wanted > 0 else 1)


func _shoot(id: StringName, slot: StringName, tier: GraphicsTier, out_dir: String) -> bool:
	var cfg: MatchConfig = MatchConfig.free_for_all([id, &"water"], &"none")
	cfg.seed_value = 5
	var hand := ScriptedInputSource.new()
	cfg.combatants[0].input_source = hand
	cfg.combatants[1].input_source = ScriptedInputSource.new()
	cfg.combatants[0].look = LookRecord.randomised(500)
	cfg.combatants[1].look = LookRecord.randomised(513)
	var scene := MatchScene.new()
	root.add_child(scene)
	var problems: PackedStringArray = scene.start(cfg, tier, false, false)
	if not problems.is_empty():
		print("MOVE_SHOTS FAILED: ", problems)
		scene.queue_free()
		return false
	scene.brawl.auto_step = false
	while scene.brawl.phase != BrawlMatch.Phase.FIGHT:
		scene.brawl.step()
	var me: Fighter = scene.world.fighters[0]
	var them: Fighter = scene.world.fighters[1]
	var shot: Array = SHOTS[slot]
	var move: MoveData = me.element.moves[slot]
	# A lane of open floor between the brazier and the ring of pillars and
	# boulders, with nothing within two metres of it, and the target just
	# inside the move's reach (the special is thrown from further off).
	var gap: float = 7.0 if slot == Sim.SLOT_RANGED else clampf(move.reach * 0.9, 1.7, 7.0)
	me.reset_for_round(STAND, AIM)
	them.reset_for_round(STAND + AIM * gap, -AIM)
	me.focus = Fighter.MAX_FOCUS
	hand.held.aim = AIM
	scene.camera.queue_free()
	var cam := FollowCamera.new()
	scene.add_child(cam)
	cam.follow(me, scene.world)
	cam.current = true
	scene.vfx.camera = cam
	# Nothing is drawn while the fight plays up to the picture: on a software
	# driver that is nearly all the time this takes. It relies on --fixed-fps
	# and would have to go if the game ever used GPU particles.
	RenderingServer.render_loop_enabled = false
	for i: int in 30:
		scene.brawl.step()
		await physics_frame
	hand.tap(int(shot[0]))
	# The element shows from the end of the startup. Take the picture a few
	# ticks later, so it is fully out; a thrown thing gets a little longer.
	var wait: int = move.startup + 3
	if slot == Sim.SLOT_RANGED:
		wait = move.startup + 8
		if move.params.has("launch_startup"):
			# A two-press move: let the first press finish, then press again
			# and catch the thing in the air.
			for i: int in move.startup + move.recovery + 4:
				scene.brawl.step()
				await physics_frame
			hand.tap(int(shot[0]))
			wait = int(move.params["launch_startup"]) + 9
	elif move.speed > 0.0 and move.behaviour != null and slot != Sim.SLOT_SIGNATURE:
		wait = move.startup + 5
	for i: int in wait:
		scene.brawl.step()
		await physics_frame
	RenderingServer.render_loop_enabled = true
	for i: int in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	var image: Image = root.get_texture().get_image()
	var path: String = "%s/move_%s_%s_%dx%d.png" % [out_dir, id, slot, image.get_width(), image.get_height()]
	var ok: bool = image.save_png(path) == OK
	# Play the move out: a picture of an attack that then does nothing is a
	# fault, not a result.
	RenderingServer.render_loop_enabled = false
	for i: int in 150:
		scene.brawl.step()
	RenderingServer.render_loop_enabled = true
	var dealt: float = Fighter.MAX_HEALTH - them.health
	if ok:
		print("saved ", path, " (", move.display_name, ") dealt=", dealt)
	if dealt <= 0.0:
		print("MOVE_SHOTS FAILED: ", move.display_name, " did no damage at ", gap, " m on open floor")
		ok = false
	scene.queue_free()
	await process_frame
	return ok
