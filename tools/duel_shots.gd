extends SceneTree
## Plays a real duel between two bots, seen as the player on the left would
## see it, and saves pictures: one at each kind of moment (default), or
## every frame of a stretch for a clip.
##
##   godot --path . --fixed-fps 60 -s tools/duel_shots.gd -- <out_dir> [trades=earth,earth] [seed=1] [rounds=1] [levels=2,2]
##         [clip=<from>-<to>] [step=2] [part=1/1] [tier=<id>] [only=<moment>,<moment>] [list] [--window=<W>x<H>]
##
## To get the sound of the same duel, frame for frame:
##   godot --path . --fixed-fps 60 --write-movie <dir>/m.png -s tools/duel_shots.gd -- <dir> list --window=64x64
## writes <dir>/m.wav beside the (tiny, empty) frames.
##
## Times are frames at 60 a second, slow motion included, so a clip plays at
## real speed. "list" prints what happens on which frame and draws nothing.

const ToolWindow := preload("res://tools/tool_window.gd")
const LONGEST: int = 60 * 60 * 4

var _frame: int = 0
var _due: Dictionary[int, String] = {}
var _had: Dictionary[String, bool] = {}
var _list: bool = false
var _hud: CanvasLayer = null


func _initialize() -> void:
	await process_frame
	var args: PackedStringArray = OS.get_cmdline_user_args()
	await ToolWindow.open(self, args)
	var out_dir: String = args[0] if args.size() > 0 else "tests/visual/out"
	var tier: GraphicsTier = GraphicsSettings.tier(&"medium")
	var seed_value: int = 1
	var rounds: int = 1
	var levels: PackedInt32Array = [2, 2]
	var from: int = -1
	var to: int = -1
	var every: int = 2
	var trades: PackedStringArray = ["earth", "earth"]
	var part := Vector2i(1, 1)
	var only: String = ""
	for a: String in args:
		var v: String = a.get_slice("=", 1)
		match a.get_slice("=", 0):
			"trades":
				trades = v.split(",")
			"seed":
				seed_value = int(v)
			"rounds":
				rounds = int(v)
			"levels":
				levels = [int(v.get_slice(",", 0)), int(v.get_slice(",", 1))]
			"clip":
				from = int(v.get_slice("-", 0))
				to = int(v.get_slice("-", 1))
			"step":
				every = int(v)
			"part":
				part = Vector2i(int(v.get_slice("/", 0)), int(v.get_slice("/", 1)))
			"tier":
				tier = GraphicsSettings.tier(StringName(v))
			"only":
				only = v
			"list":
				_list = true
	DirAccess.make_dir_recursive_absolute(out_dir)
	seed(seed_value)
	var cfg: MatchConfig = MatchConfig.duel(StringName(trades[0]), StringName(trades[1]))
	cfg.first_warmup_ticks = DuelDirector.INTRO_TICKS
	cfg.rounds_to_win = rounds
	cfg.seed_value = seed_value
	for i: int in 2:
		cfg.combatants[i].controller = &"bot"
		cfg.combatants[i].input_source = DuelistBot.new(seed_value * 31 + i * 7919 + 1, levels[i] as DuelistBot.Level)
		cfg.combatants[i].display_name = "You" if i == 0 else "Bot"
	SeatLooks.dress(cfg)
	var scene := MatchScene.new()
	scene.follow_seat = 0
	root.add_child(scene)
	var problems: PackedStringArray = scene.start(cfg, tier, true, false)
	if not problems.is_empty():
		print("DUEL_SHOTS FAILED: ", problems)
		quit(1)
		return
	_hud = scene.hud
	# The theme, for when this is run with --write-movie to get the sound.
	var house := HouseSound.new()
	root.add_child(house)
	house.set_mood(&"wait")
	scene.sound.mood_changed.connect(house.set_mood)
	scene.sound.shook.connect(house.duck)
	if from >= 0:
		var span: int = to - from
		var first: int = from + span * (part.x - 1) / part.y
		to = from + span * part.x / part.y
		first += posmod(-(first - from), every)
		await _clip(first, to, from, every, out_dir)
		return
	_watch(scene)
	var saved: int = 0
	var drawing: bool = DisplayServer.get_name() != "headless" and not _list
	var end_at: int = LONGEST
	while _frame < end_at:
		var now: String = _due.get(_frame, "")
		var wanted: bool = now != "" and drawing and _chosen(now, only)
		# Only the frames that are kept, and two before each so the renderer
		# has settled. Relies on --fixed-fps.
		var soon: bool = false
		for ahead: int in [1, 2]:
			soon = soon or (_due.has(_frame + ahead) and _chosen(_due[_frame + ahead], only))
		_draw(drawing and (wanted or soon))
		await process_frame
		if wanted:
			await RenderingServer.frame_post_draw
			if root.get_texture().get_image().save_png("%s/duel_%s.png" % [out_dir, now]) == OK:
				saved += 1
				print("saved duel_%s.png at frame %d" % [now, _frame])
			if only != "" and saved == only.split(",").size():
				break  # Those were the ones asked for.
		_frame += 1
		if scene.brawl.phase == BrawlMatch.Phase.MATCH_END and end_at == LONGEST:
			end_at = _frame + 100
	var want: int = _had.size() if only == "" else only.split(",").size()
	print("DUEL_SHOTS_RESULT saved=%d expected=%d frames=%d adapter=%s" % [saved, want, _frame, RenderingServer.get_video_adapter_name()])
	quit(0 if saved == want or _list else 1)


static func _chosen(moment: String, only: String) -> bool:
	return only == "" or moment in only.split(",")


## Draw the coming frame or skip it. The display asks for a new frame
## whenever it redraws itself, even with the render loop off, and so do some
## effects, so both are switched off in between. They keep counting.
func _draw(on: bool) -> void:
	RenderingServer.render_loop_enabled = on
	_hud.visible = on
	root.disable_3d = not on


func _clip(first: int, last: int, base: int, every: int, out_dir: String) -> void:
	var saved: int = 0
	while _frame < last:
		var keep: bool = _frame >= first and (_frame - first) % every == 0
		_draw(keep or (_frame >= first - 4 and _frame < first))
		await process_frame
		if keep:
			await RenderingServer.frame_post_draw
			if root.get_texture().get_image().save_jpg("%s/f_%05d.jpg" % [out_dir, (_frame - base) / every], 0.94) == OK:
				saved += 1
		_frame += 1
	print("DUEL_CLIP_RESULT saved=%d" % saved)
	quit(0)


## Ask for a picture of each kind of moment the first time it comes by.
func _watch(scene: MatchScene) -> void:
	_ask("intro_a", 40)
	_ask("intro_b", DuelDirector.FACE_TICKS + 40)
	_ask("round", DuelDirector.FACE_TICKS * 2 + DuelDirector.GLIDE_TICKS + 20)
	_ask("start", DuelDirector.INTRO_TICKS + 20)
	_ask("open", DuelDirector.INTRO_TICKS + 90)
	scene.world.cue.connect(_on_cue)
	scene.world.combat_event.connect(_on_event)


func _on_cue(cue_name: StringName, _at: Vector3, _element: StringName, _data: Dictionary) -> void:
	if _list:
		print("%5d cue %s" % [_frame, cue_name])
	if cue_name in [&"launch", &"cover_rubble", &"rock_raised", &"quarry_ring"]:
		_ask(String(cue_name), 6)


func _on_event(e: CombatEvent) -> void:
	if _list:
		print("%5d %s" % [_frame, e.describe()])
	match e.type:
		CombatEvent.Type.HIT, CombatEvent.Type.GUARD, CombatEvent.Type.PERFECT_GUARD, CombatEvent.Type.GUARD_BREAK:
			_ask("%s_%s" % [String(CombatEvent.Type.keys()[e.type]).to_lower(), e.move_id], 4)
		CombatEvent.Type.KNOCKOUT:
			_ask("knockout", 24)
			_ask("knockout_late", 110)
			_ask("round_over", 170)
		CombatEvent.Type.MATCH_OVER:
			_ask("winner", 60)


func _ask(moment: String, after: int) -> void:
	if _had.has(moment):
		return
	_had[moment] = true
	var at: int = _frame + after
	while _due.has(at):
		at += 1
	_due[at] = moment
