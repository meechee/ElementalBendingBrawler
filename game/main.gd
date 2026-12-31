extends Node
## Entry point. Shows the setup menu, runs a match, comes back.
##
## Command line (after `--`):
##   --demo           skip the menu and run a six-bot brawl
##   --viewer[=trade] skip the menu and open the move viewer (earth, water,
##                    air or fire; earth when no trade is named)
##   --tier=<id>      ultra, high, medium or low for this run
##
##   --display=<id>   fullscreen, exclusive or windowed for this run
##   --window=<W>x<H> a window of exactly this size for this run
##
## The window opens fullscreen at the screen's own resolution. The menu's
## Display choice and F11 change that and are remembered. Godot's own
## --windowed and --resolution cannot reach a game that opens fullscreen
## (see DisplaySettings), which is why the two arguments above exist.
##   --selfcheck      with --demo: play 300 ticks, print SELFCHECK ..., quit.
##                    CI runs this against the exported build to prove the
##                    packed game finds its data and plays.

var _menu: SetupMenu
var _scene: MatchScene
var _viewer: MoveViewer
var _over: bool = false
var _selfcheck: bool = false


func _ready() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	_selfcheck = args.has("--selfcheck")
	# The whole screen at its own resolution unless the player chose
	# otherwise, in the menu or on the command line.
	DisplaySettings.apply_at_startup(get_window(), args)
	if args.has("--demo") or _selfcheck:
		var cfg: MatchConfig = MatchConfig.free_for_all(
			[&"earth", &"water", &"air", &"fire", &"earth", &"fire"], &"bot")
		for i: int in cfg.combatants.size():
			cfg.combatants[i].display_name = "Bot %d" % (i + 1)
			cfg.combatants[i].look = LookRecord.randomised(500 + i * 13)
		_start(cfg)
	elif _viewer_trade_from_args() != &"":
		_open_viewer(_viewer_trade_from_args())
	else:
		_show_menu()


func _physics_process(_delta: float) -> void:
	if not _selfcheck or _scene == null or _scene.world == null or _scene.world.tick < 300:
		return
	_selfcheck = false
	var moved: int = 0
	for f: Fighter in _scene.world.fighters:
		if f.pos2().distance_to(_scene.arena.spawn_points(6)[f.slot]["position"]) > 0.5:
			moved += 1
	var ok: bool = ElementRegistry.ids().size() == 4 and ElementRegistry.problems().is_empty() \
		and GraphicsSettings.tiers().size() == 4 and _scene.world.fighters.size() == 6 and moved >= 4
	print("SELFCHECK %s title=\"%s\" elements=%d tiers=%d fighters=%d moved=%d tick=%d display=%s window=%dx%d" % [
		"PASSED" if ok else "FAILED", GameInfo.TITLE, ElementRegistry.ids().size(),
		GraphicsSettings.tiers().size(), _scene.world.fighters.size(), moved, _scene.world.tick,
		DisplaySettings.startup_decision, get_window().size.x, get_window().size.y])
	get_tree().quit(0 if ok else 1)


func _tier_from_args() -> GraphicsTier:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--tier="):
			return GraphicsSettings.tier(StringName(arg.trim_prefix("--tier=")))
	return null


func _viewer_trade_from_args() -> StringName:
	for arg: String in OS.get_cmdline_user_args():
		if arg == "--viewer":
			return &"earth"
		if arg.begins_with("--viewer="):
			return StringName(arg.trim_prefix("--viewer="))
	return &""


func _show_menu() -> void:
	if _scene != null:
		_scene.queue_free()
		_scene = null
	if _viewer != null:
		_viewer.queue_free()
		_viewer = null
	_over = false
	_menu = SetupMenu.new()
	add_child(_menu)
	_menu.start_requested.connect(_start)
	_menu.viewer_requested.connect(_open_viewer)


## The move viewer (game/viewer) in place of the menu.
func _open_viewer(trade: StringName = &"earth") -> void:
	var tier: GraphicsTier = _tier_from_args()
	if tier == null and _menu != null:
		tier = _menu.selected_tier()
	if _menu != null:
		_menu.queue_free()
		_menu = null
	_viewer = MoveViewer.new()
	_viewer.name = "MoveViewer"
	add_child(_viewer)
	_viewer.open(trade if ElementRegistry.get_element(trade) != null else &"earth", tier)
	_viewer.closed.connect(_show_menu)


func _start(cfg: MatchConfig) -> void:
	var tier: GraphicsTier = _tier_from_args()
	if tier == null and _menu != null:
		tier = _menu.selected_tier()
	if _menu != null:
		_menu.queue_free()
		_menu = null
	_scene = MatchScene.new()
	add_child(_scene)
	var problems: PackedStringArray = _scene.start(cfg, tier)
	if not problems.is_empty():
		push_error("Match could not start: %s" % ", ".join(problems))
		_show_menu()
		return
	_scene.finished.connect(func() -> void: _over = true)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F11:
		# F11 flips between the whole screen and a window, and remembers it.
		var now: StringName = &"windowed" if get_window().mode != Window.MODE_WINDOWED else &"fullscreen"
		DisplaySettings.save_choice(now)
		DisplaySettings.apply(now, get_window())
		get_viewport().set_input_as_handled()
		return
	if _scene == null:
		return
	var leave: bool = event.is_action_pressed(&"ui_cancel")
	if _over and (event.is_action_pressed(&"ui_accept")
			or (event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_START)):
		leave = true
	if leave:
		get_viewport().set_input_as_handled()
		_show_menu()
