extends Node
## Entry point: title screen, matches, results, and the ways between them.
##
## Command line (after `--`):
##   --duel[=easy|normal|hard]  skip the title and start a duel
##   --trades=<yours>,<theirs>  with --duel: who fights (earth, water, air, fire)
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

## Seconds the card with both names stands before a first fight, and before
## the same two meet again.
const FIRST_CARD: float = 2.4
const AGAIN_CARD: float = 0.8

## Music and menu sounds. It outlives every screen, so the theme never
## starts over between them.
var house: HouseSound
var _title: TitleScreen
var _menu: SetupMenu
var _scene: MatchScene
var _viewer: MoveViewer
var _pause: PauseMenu
var _result: DuelResult
## The card with both names, from the click until the match is there to hold it.
var _sheet: CanvasLayer
var _over: bool = false
## The bot level of the duel being played, or -1 for a custom match.
var _duel_level: int = -1
## Who the other fighter in it is.
var _rival: StringName = &""
var _selfcheck: bool = false
var _leaving: bool = false


func _ready() -> void:
	# The window's own close button leaves the same way the menu does.
	get_tree().auto_accept_quit = false
	var args: PackedStringArray = OS.get_cmdline_user_args()
	_selfcheck = args.has("--selfcheck")
	# The whole screen at its own resolution unless the player chose
	# otherwise, in the menu or on the command line.
	DisplaySettings.apply_at_startup(get_window(), args)
	PlayerSettings.apply()
	house = HouseSound.new()
	add_child(house)
	if args.has("--demo") or _selfcheck:
		var cfg: MatchConfig = MatchConfig.free_for_all(
			[&"earth", &"water", &"air", &"fire", &"earth", &"fire"], &"bot")
		for i: int in cfg.combatants.size():
			cfg.combatants[i].display_name = "Bot %d" % (i + 1)
		SeatLooks.dress(cfg)
		_start(cfg)
	elif _duel_from_args() >= 0:
		start_duel(_duel_from_args())
	elif _viewer_trade_from_args() != &"":
		_open_viewer(_viewer_trade_from_args())
	else:
		show_title()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		leave()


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
	leave(0 if ok else 1)


## Every way out of the game comes through here, for two reasons.
## The mixer lets go of a sound a moment after it is stopped, and quitting
## before that is reported as a leak. And the engine never finishes quitting
## while shaders are still waiting to be prepared, as they are for the first
## seconds of a run: the window stays, frozen. They are prepared in the order
## they were asked for, so an empty job sent to the back of the same line is
## done once nothing is left waiting.
func leave(code: int = 0) -> void:
	if _leaving:
		return
	_leaving = true
	get_tree().root.disable_3d = true
	if _scene != null:
		_scene.queue_free()
		_scene = null
	house.stop()
	for i: int in 6:
		await get_tree().process_frame
		# The mixer keeps real time, whatever clock the game is run on.
		OS.delay_msec(20)
	var last_in_line: int = WorkerThreadPool.add_task(func() -> void: pass, false, "leaving")
	while not WorkerThreadPool.is_task_completed(last_in_line):
		await get_tree().process_frame
		OS.delay_msec(5)
	WorkerThreadPool.wait_for_task_completion(last_in_line)
	get_tree().quit(code)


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


func _duel_from_args() -> int:
	for arg: String in OS.get_cmdline_user_args():
		if arg == "--duel":
			return DuelistBot.Level.NORMAL
		if arg.begins_with("--duel="):
			return maxi(0, ["easy", "normal", "hard"].find(arg.trim_prefix("--duel=").to_lower()))
	return -1


## Take down whatever is up.
func _clear() -> void:
	for up: Node in [_title, _menu, _scene, _viewer, _pause, _result, _sheet]:
		if up != null and is_instance_valid(up):
			up.queue_free()
	_title = null
	_menu = null
	_scene = null
	_viewer = null
	_pause = null
	_result = null
	_sheet = null
	_over = false
	house.hushed = false


func show_title(page: StringName = &"main") -> void:
	_clear()
	house.set_mood(&"title")
	_title = TitleScreen.new()
	add_child(_title)
	_title.duel_requested.connect(start_duel)
	_title.custom_requested.connect(show_custom)
	_title.viewer_requested.connect(_open_viewer)
	_title.quit_requested.connect(leave)
	if page != &"main":
		_title.show_page(page)


## Six seats to fill as you like.
func show_custom() -> void:
	_clear()
	house.set_mood(&"title")
	_menu = SetupMenu.new()
	add_child(_menu)
	_menu.start_requested.connect(_start_custom)
	_menu.viewer_requested.connect(_open_viewer)
	_menu.back_requested.connect(show_title)


## You against the bot at `level` (DuelistBot.Level).
static func duel_config(level: int, mine: StringName = &"earth", theirs: StringName = &"earth") -> MatchConfig:
	var cfg: MatchConfig = MatchConfig.duel(mine, theirs)
	cfg.first_warmup_ticks = DuelDirector.INTRO_TICKS
	cfg.seed_value = int(Time.get_ticks_usec() % 100000) + 1
	cfg.combatants[0].controller = &"keyboard"
	cfg.combatants[0].display_name = "You"
	cfg.combatants[1].controller = &"bot"
	cfg.combatants[1].device = clampi(level, 0, 2) + 1
	cfg.combatants[1].display_name = TitleScreen.RIVALS[clampi(level, 0, 2)]
	SeatLooks.dress(cfg)
	return cfg


## `again` keeps the rival of the last duel, if chance picked them.
func start_duel(level: int, again: bool = false) -> void:
	var ids: Array[StringName] = ElementRegistry.ids()
	var mine: StringName = ids[int(PlayerSettings.value(&"duel_mine"))]
	var theirs: int = int(PlayerSettings.value(&"duel_theirs"))
	if theirs < ids.size():
		_rival = ids[theirs]
	elif not again or _rival == &"":
		_rival = ids[randi() % ids.size()]
	for arg: String in OS.get_cmdline_user_args():
		var asked: PackedStringArray = arg.trim_prefix("--trades=").split(",")
		if arg.begins_with("--trades=") and asked.size() == 2 and ids.has(StringName(asked[0])) and ids.has(StringName(asked[1])):
			mine = StringName(asked[0])
			_rival = StringName(asked[1])
	var cfg: MatchConfig = duel_config(level, mine, _rival)
	if _last_input_was_pad():
		cfg.combatants[0].controller = &"gamepad"
		cfg.combatants[0].device = _pad
	_start(cfg, AGAIN_CARD if again else FIRST_CARD)
	_duel_level = level


func _start_custom(cfg: MatchConfig) -> void:
	_duel_level = -1
	_start(cfg)


## The move viewer (game/viewer) in place of the menu.
func _open_viewer(trade: StringName = &"earth") -> void:
	var tier: GraphicsTier = _tier_from_args()
	_clear()
	house.set_mood(&"off")
	_viewer = MoveViewer.new()
	_viewer.name = "MoveViewer"
	add_child(_viewer)
	_viewer.open(trade if ElementRegistry.get_element(trade) != null else &"earth", tier)
	_viewer.closed.connect(show_title)


func _start(cfg: MatchConfig, card_seconds: float = FIRST_CARD) -> void:
	_clear()
	if DisplayServer.get_name() != "headless":
		# Building a match takes a good part of a second. A click is answered
		# at once with the card, and the work waits until everything on it has
		# come to rest, where nobody can see that the picture stands still.
		var sheet: CanvasLayer = VersusCard.sheet(cfg)
		_sheet = sheet
		add_child(sheet)
		while _sheet == sheet and (sheet.get_child(0) as VersusCard).age < VersusCard.AT_REST:
			await get_tree().process_frame
		if _sheet != sheet:
			return  # something else was asked for in the meantime
	_scene = MatchScene.new()
	_scene.card_seconds = card_seconds
	add_child(_scene)
	if _sheet != null:
		_sheet.reparent(_scene)
		_scene.curtain = _sheet
		_sheet = null
	var problems: PackedStringArray = _scene.start(cfg, _tier_from_args())
	if not problems.is_empty():
		push_error("Match could not start: %s" % ", ".join(problems))
		show_title()
		return
	_scene.finished.connect(_on_finished)
	_scene.sound.mood_changed.connect(house.set_mood)
	_scene.sound.shook.connect(house.duck)
	house.set_mood(&"wait")


func _on_finished() -> void:
	_over = true
	if _duel_level < 0 or not (_scene.hud is DuelHud):
		return
	_result = DuelResult.new()
	add_child(_result)
	_result.rematch.connect(func() -> void: start_duel(_duel_level, true))
	_result.other_level.connect(func() -> void: show_title(&"level"))
	_result.left.connect(show_title)
	var hud: DuelHud = _scene.hud
	_result.show_result(_scene.brawl, hud.tally, hud.mine)


func _open_pause() -> void:
	house.hushed = true
	_pause = PauseMenu.new()
	_pause.resumed.connect(func() -> void: house.hushed = false)
	_pause.left.connect(show_title)
	_pause.restarted.connect(func() -> void:
		if _duel_level >= 0:
			start_duel(_duel_level, true)
		else:
			show_custom())
	add_child(_pause)


# Which device the menu was worked with decides which one the duel is
# played with.
var _pad: int = -1


func _last_input_was_pad() -> bool:
	return _pad >= 0


func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton:
		_pad = event.device
	elif event is InputEventKey or event is InputEventMouseButton:
		_pad = -1
	# Any button gets you out of the introduction.
	if _scene != null and _scene.director != null and event.is_pressed() and not event.is_echo() \
			and (event is InputEventKey or event is InputEventMouseButton or event is InputEventJoypadButton) \
			and not event.is_action_pressed(&"ui_cancel"):
		_scene.director.skip_intro()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F11:
		# F11 flips between the whole screen and a window, and remembers it.
		var now: StringName = &"windowed" if get_window().mode != Window.MODE_WINDOWED else &"fullscreen"
		DisplaySettings.save_choice(now)
		DisplaySettings.apply(now, get_window())
		get_viewport().set_input_as_handled()
		return
	if _scene == null or _result != null or (_pause != null and is_instance_valid(_pause)):
		return
	var start: bool = event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_START
	if _over:
		if event.is_action_pressed(&"ui_accept") or event.is_action_pressed(&"ui_cancel") or start:
			get_viewport().set_input_as_handled()
			show_title()
	elif event.is_action_pressed(&"ui_cancel") and not (event is InputEventJoypadButton) or start:
		# On a gamepad the button for "cancel" is also the signature.
		get_viewport().set_input_as_handled()
		_open_pause()
