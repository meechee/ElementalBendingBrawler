extends SceneTree
## Renders the marks a fight leaves on the floor from the player's camera, and
## from above with every kind at its limit, for checking by eye. Fails if a
## picture is missing. Needs a real or software graphics driver.
##
##   godot --path . --fixed-fps 60 -s tools/ground_shots.gd -- <out_dir> [tier=<id>] [only=<scene>] [--window=<W>x<H>]

const ToolWindow := preload("res://tools/tool_window.gd")
const SCENES: Array[StringName] = [&"marks", &"steam", &"inside", &"stones", &"limits"]
const STAND := Vector2(-2.5, 3.2)


func _initialize() -> void:
	await process_frame
	var args: PackedStringArray = OS.get_cmdline_user_args()
	await ToolWindow.open(self, args)
	var out_dir: String = args[0] if args.size() > 0 else "tests/visual/out"
	var tier: GraphicsTier = GraphicsSettings.tier(&"medium")
	var only: String = ""
	for a: String in args:
		if a.begins_with("tier="):
			tier = GraphicsSettings.tier(StringName(a.trim_prefix("tier=")))
		elif a.begins_with("only="):
			only = a.trim_prefix("only=")
	DirAccess.make_dir_recursive_absolute(out_dir)
	var saved: int = 0
	var wanted: int = 0
	for which: StringName in SCENES:
		if only != "" and String(which) != only:
			continue
		wanted += 1
		if await _shoot(which, tier, out_dir):
			saved += 1
	print("GROUND_SHOTS_RESULT saved=%d expected=%d" % [saved, wanted])
	quit(0 if saved == wanted and wanted > 0 else 1)


func _shoot(which: StringName, tier: GraphicsTier, out_dir: String) -> bool:
	var who: Array[StringName] = [&"earth", &"water", &"fire"]
	if which == &"limits":
		who = [&"earth", &"water", &"air", &"fire", &"earth", &"fire"]
	var cfg: MatchConfig = MatchConfig.free_for_all(who, &"none")
	cfg.seed_value = 5
	for i: int in cfg.combatants.size():
		cfg.combatants[i].input_source = ScriptedInputSource.new()
		cfg.combatants[i].look = LookRecord.randomised(500 + i * 13)
	var scene := MatchScene.new()
	root.add_child(scene)
	var problems: PackedStringArray = scene.start(cfg, tier, false, false)
	if not problems.is_empty():
		print("GROUND_SHOTS FAILED: ", problems)
		return false
	scene.brawl.auto_step = false
	while scene.brawl.phase != BrawlMatch.Phase.FIGHT:
		scene.brawl.step()
	var w: SimWorld = scene.world
	var g: Ground = w.ground
	var r: GroundRules = g.rules
	if which != &"limits":
		w.fighters[0].reset_for_round(STAND, Vector2(1, 0))
		w.fighters[1].reset_for_round(STAND + Vector2(6.0, 0.0), Vector2(-1, 0))
		w.fighters[2].reset_for_round(STAND + Vector2(7.5, 2.6), Vector2(-1, 0))
		scene.camera.queue_free()
		var cam := FollowCamera.new()
		scene.add_child(cam)
		cam.follow(w.fighters[0], w)
		cam.current = true
		scene.vfx.camera = cam
	match which:
		&"marks":
			g._add(Ground.Kind.WET, STAND + Vector2(3.6, -1.6), r.wet_radius, r.wet_ticks, 1)
			g._add(Ground.Kind.FIRE, STAND + Vector2(4.0, 2.2), r.fire_radius, r.fire_ticks, 2)
		&"steam":
			g._add(Ground.Kind.WET, STAND + Vector2(3.0, -2.6), r.wet_radius, r.wet_ticks, 1)
			g._add(Ground.Kind.STEAM, STAND + Vector2(6.0, 0.0), r.steam_radius, r.steam_ticks, -1)
		&"inside":
			g._add(Ground.Kind.STEAM, STAND + Vector2(0.8, 0.0), r.steam_radius, r.steam_ticks, -1)
		&"stones":
			for i: int in 3:
				var c: Cover = _slab(w, STAND + Vector2(4.0, -2.2 + i * 2.2))
				if i == 1:
					c.soak(r.mud_share)
				elif i == 2:
					c.heat(r.glow_ticks)
		&"limits":
			for i: int in 6:
				var way := Vector2.from_angle(TAU * i / 6.0)
				g._add(Ground.Kind.WET, way * 8.6 + way.orthogonal() * 2.2, r.wet_radius, r.wet_ticks, i)
				g._add(Ground.Kind.FIRE, way * 5.0, r.fire_radius, r.fire_ticks, i)
				if i < 3:
					g._add(Ground.Kind.STEAM, Vector2.from_angle(TAU * i / 3.0 + 0.5) * 10.5, r.steam_radius, r.steam_ticks, -1)
				_slab(w, way * 11.0 - way.orthogonal() * 2.5)
	RenderingServer.render_loop_enabled = false
	for i: int in 45:
		scene.brawl.step()
		await physics_frame
	RenderingServer.render_loop_enabled = true
	for i: int in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	var image: Image = root.get_texture().get_image()
	var path: String = "%s/ground_%s_%dx%d.png" % [out_dir, which, image.get_width(), image.get_height()]
	var ok: bool = image.save_png(path) == OK
	print("saved ", path)
	scene.queue_free()
	await process_frame
	return ok


## A slab as the Stonewright's heavy raises it.
func _slab(w: SimWorld, at: Vector2) -> Cover:
	var def: ElementDef = ElementRegistry.get_element(&"earth")
	var move: MoveData = def.moves[Sim.SLOT_HEAVY]
	var c: Cover = Cover.spawn_raised(w, at, move.radius, float(move.params["slab_height"]),
		w.ground.rules.stone_durability, w.ground.rules.stone_ticks, -1)
	var visual: Node3D = move.effect.new()
	visual.name = "Whole"
	visual.call(&"setup", def, move)
	visual.call(&"rise")
	c.add_child(visual)
	return c
