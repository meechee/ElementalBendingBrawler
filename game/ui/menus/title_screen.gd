class_name TitleScreen
extends Control
## The first thing you see: the arena, two fighters, and a torn sheet of
## paper down the left with the menu on it.

signal duel_requested(level: int)
signal custom_requested
signal viewer_requested
signal quit_requested

const LEVELS: Array[Array] = [
	["Easy", "Slow to react. A good first fight."],
	["Normal", "Guards, keeps its distance, punishes misses."],
	["Hard", "Meets your blows with perfect guards."],
]
## What the opponent is called at each level: ranks of a stonemasons' guild.
const RIVALS: Array[String] = ["Apprentice", "Journeyman", "Master"]
const SHEET: float = 900.0

## False for tests and for tools that only want the menu.
var with_stage: bool = true
var stage: TitleStage
## Who fights in the duel.
var mine: ChoiceRow
var theirs: ChoiceRow
var _pages: Dictionary[StringName, Control] = {}
var _back_to: StringName = &"main"
var _at: StringName = &""
var _layout: Control
var _focus_after: Dictionary[StringName, Control] = {}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if with_stage and DisplayServer.get_name() != "headless":
		stage = TitleStage.new()
		add_child(stage)
		stage.build(GraphicsSettings.load_choice())
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var paper := Sheet.new()
	add_child(paper)
	_layout = Control.new()
	_layout.set_anchors_preset(Control.PRESET_FULL_RECT)
	_layout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_layout)
	var words: PackedStringArray = GameInfo.TITLE.to_upper().split(" ")
	for i: int in words.size():
		var line: Label = UiKit.label(words[i], 104, UiKit.INK, true)
		line.position = Vector2(86, 70 + i * 112)
		_layout.add_child(line)
	var chips := Chips.new()
	chips.position = Vector2(94, 312)
	_layout.add_child(chips)

	var main: VBoxContainer = _page(&"main")
	_add(main, StripButton.make("Fight", func() -> void: show_page(&"level"), 74, "One against one, first to three rounds"))
	_add(main, StripButton.make("Custom match", func() -> void: custom_requested.emit(), 44, "Up to six fighters, any trade"))
	_add(main, StripButton.make("Move viewer", func() -> void: viewer_requested.emit(), 44))
	_add(main, StripButton.make("Settings", func() -> void: show_page(&"settings"), 44))
	_add(main, StripButton.make("Quit", func() -> void: quit_requested.emit(), 44))
	var level: VBoxContainer = _page(&"level")
	var trades: PackedStringArray = []
	for id: StringName in ElementRegistry.ids():
		trades.append(ElementRegistry.get_element(id).element_name)
	mine = ChoiceRow.make("You", trades, int(PlayerSettings.value(&"duel_mine")), func(at: int) -> void:
		PlayerSettings.put(&"duel_mine", at)
		_show_fighters())
	trades.append("Anyone")
	theirs = ChoiceRow.make("Rival", trades, int(PlayerSettings.value(&"duel_theirs")), func(at: int) -> void:
		PlayerSettings.put(&"duel_theirs", at)
		_show_fighters())
	_add(level, mine)
	_add(level, theirs)
	for i: int in LEVELS.size():
		_add(level, StripButton.make(LEVELS[i][0], func() -> void: duel_requested.emit(i), 52, LEVELS[i][1]))
	_add(level, StripButton.make("Back", func() -> void: show_page(&"main"), 44))
	var settings := SettingsPanel.new()
	settings.name = "SettingsPage"
	settings.position = Vector2(56, 372)
	settings.visible = false
	settings.closed.connect(func() -> void: show_page(&"main"))
	_layout.add_child(settings)
	_pages[&"settings"] = settings
	_show_fighters()
	show_page(&"main")


## The row wears its trade's colour, and the two in the arena are who will
## fight.
func _show_fighters() -> void:
	var ids: Array[StringName] = ElementRegistry.ids()
	mine.accent = _strip_of(ids[mine.index])
	theirs.accent = _strip_of(ids[theirs.index]) if theirs.index < ids.size() else UiKit.INK
	for b: Node in _layout.find_children("*", "Button", true, false):
		if b is StripButton:
			(b as StripButton).accent = mine.accent
	mine.queue_redraw()
	theirs.queue_redraw()
	if stage != null:
		stage.cast(ids[mine.index], ids[theirs.index] if theirs.index < ids.size() else ids[randi() % ids.size()])


## A trade's colour, dark enough for pale lettering to be read on it.
static func _strip_of(trade: StringName) -> Color:
	var c: Color = ElementRegistry.get_element(trade).shadow
	while c.get_luminance() > 0.42:
		c = c.darkened(0.06)
	return c


func show_page(id: StringName) -> void:
	if _at != &"":
		_pages[_at].visible = false
		if id == &"main" and is_inside_tree():
			UiKit.heard(&"back")
	var came_from: StringName = _at
	_at = id
	_pages[id].visible = true
	if id == &"settings":
		(_pages[id] as SettingsPanel).focus_first()
	else:
		var first: Control = _focus_after.get(id)
		if id == &"main" and came_from == &"settings":
			first = _button(id, "Settings")
		elif id == &"level":
			# Normal is where most people should start.
			first = _button(id, LEVELS[1][0])
		if first != null and is_inside_tree():
			first.grab_focus()


func page() -> StringName:
	return _at


func _button(id: StringName, line: String) -> Control:
	for child: Node in _pages[id].get_children():
		if child is Button and (child as Button).text == line:
			return child
	return null


func _page(id: StringName) -> VBoxContainer:
	var col := VBoxContainer.new()
	col.name = String(id).capitalize().replace(" ", "") + "Page"
	col.position = Vector2(66, 384)
	col.add_theme_constant_override(&"separation", 14)
	col.visible = false
	_layout.add_child(col)
	_pages[id] = col
	return col


func _add(col: Control, item: Control) -> void:
	item.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	col.add_child(item)
	for id: StringName in _pages:
		if _pages[id] == col and not _focus_after.has(id):
			_focus_after[id] = item


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel") and _at == &"level":
		get_viewport().set_input_as_handled()
		show_page(&"main")


## The torn sheet, from the left edge of the screen to a ragged edge.
class Sheet extends Control:
	func _init() -> void:
		set_anchors_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)

	func _draw() -> void:
		for layer: int in 2:
			var points := PackedVector2Array([Vector2(-10, -10)])
			var out: float = SHEET + (26.0 if layer == 0 else 0.0)
			var steps: int = 26
			for i: int in steps + 1:
				var y: float = lerpf(-10.0, size.y + 10.0, float(i) / steps)
				var rough: float = float(hash([i, 5]) % 100) / 100.0 - 0.5
				points.append(Vector2(out + 60.0 - y * 0.13 + rough * (22.0 + layer * 6.0), y))
			points.append(Vector2(-10, size.y + 10.0))
			draw_colored_polygon(points, UiKit.INK if layer == 0 else UiKit.PAPER)


## The four trades' colours, as four cut chips.
class Chips extends Control:
	func _draw() -> void:
		var x: float = 0.0
		for id: StringName in [&"earth", &"water", &"air", &"fire"]:
			var def: ElementDef = ElementRegistry.get_element(id)
			if def == null:
				continue
			draw_colored_polygon(PackedVector2Array([Vector2(x + 10, 0), Vector2(x + 122, 0), Vector2(x + 112, 20), Vector2(x, 20)]), def.main)
			x += 128.0
