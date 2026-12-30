extends Node
## Entry point. Shows the setup menu, runs a match, comes back.
##
## Command line (after `--`):
##   --demo           skip the menu and run a six-bot brawl
##   --tier=<id>      ultra, high, medium or low for this run

var _menu: SetupMenu
var _scene: MatchScene
var _over: bool = false


func _ready() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.has("--demo"):
		var cfg: MatchConfig = MatchConfig.free_for_all(
			[&"earth", &"water", &"air", &"fire", &"earth", &"fire"], &"bot")
		for i: int in cfg.combatants.size():
			cfg.combatants[i].display_name = "Bot %d" % (i + 1)
			cfg.combatants[i].look = LookRecord.randomised(500 + i * 13)
		_start(cfg)
	else:
		_show_menu()


func _tier_from_args() -> GraphicsTier:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--tier="):
			return GraphicsSettings.tier(StringName(arg.trim_prefix("--tier=")))
	return null


func _show_menu() -> void:
	if _scene != null:
		_scene.queue_free()
		_scene = null
	_over = false
	_menu = SetupMenu.new()
	add_child(_menu)
	_menu.start_requested.connect(_start)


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
	if _scene == null:
		return
	var leave: bool = event.is_action_pressed(&"ui_cancel")
	if _over and (event.is_action_pressed(&"ui_accept")
			or (event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_START)):
		leave = true
	if leave:
		get_viewport().set_input_as_handled()
		_show_menu()
