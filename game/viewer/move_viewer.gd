class_name MoveViewer
extends Node
## The move viewer. Pick a trade, play any of its moves on a sparring
## partner, slow it down, step it a tick or a drawing at a time, loop it, and
## look at it from anywhere. What it shows is the real simulation answering
## scripted presses (see MoveStage), so a move looks here as it does in a
## match.
##
## Keys: Space play or pause. Left and Right step one tick, with Shift one
## drawing. Up and Down change the move. 1 2 3 4 set the speed. L loops,
## R restarts, C changes the camera, Tab changes the trade, H hides the
## panels, Esc goes back. Drag to turn the camera, wheel to move in and out.

signal closed

const INK := Color(0.16, 0.13, 0.17)
const PAPER := Color(0.97, 0.94, 0.86)
const BEAT_NAMES: Array[String] = ["gather", "strike", "settle"]
const VIEWS: Array[Array] = [
	[&"side", "Side"], [&"three_quarter", "Three-quarter"], [&"front", "Front"],
	[&"behind", "Behind"], [&"above", "Above"], [&"low", "Low"],
]
## The real art each trade's motion is drawn from.
const BASIS: Dictionary[StringName, String] = {
	&"earth": "Hung Gar, with Chu Gar up close: low rooted stances and short, heavy bridges.",
	&"water": "Yang tai chi, with Chen-style bursts: circles that take a push and send it back.",
	&"air": "Baguazhang: walking the circle, turning palms, never where the blow lands.",
	&"fire": "Northern Shaolin: long kicks, leaps and straight lines.",
}
const WHAT_IT_SHOWS: Dictionary[StringName, String] = {
	&"idle": "The ready stance, held between moves.",
	&"run": "Footwork at full walking speed.",
	&"guard": "Guard held while the partner throws a light attack at it.",
	&"hit": "A light attack landing on this fighter.",
	&"hit_heavy": "A heavy attack landing on this fighter.",
	&"hit_back": "A light attack landing from behind.",
	&"knockdown": "The hit that ends a round.",
}
## How much floor the picture keeps either side of the two fighters, metres.
const MARGIN: float = 3.2

var stage: MoveStage
var camera: OrbitCamera
var trade: StringName = &"earth"

var _with_visuals: bool = true
var _ui: CanvasLayer
var _trade_pick: OptionButton
var _take_box: VBoxContainer
var _take_buttons: Array[Button] = []
var _view_buttons: Array[Button] = []
var _speed_buttons: Array[Button] = []
var _play: Button
var _loop: Button
var _timeline: MoveTimeline
var _readout: Label
var _card_title: Label
var _card_key: Label
var _card_body: Label
var _view: int = 0
var _base_distance: float = 7.4
var _dragging: bool = false


## Put the viewer on screen with `trade_id` on the floor. `with_visuals`
## false builds the stage with nothing to draw, for tests.
func open(trade_id: StringName = &"earth", tier: GraphicsTier = null, with_visuals: bool = true) -> void:
	_with_visuals = with_visuals
	if with_visuals:
		GraphicsSettings.apply(tier if tier != null else GraphicsSettings.load_choice(), get_viewport())
	_build_ui()
	show_trade(trade_id)


func show_trade(id: StringName) -> void:
	if ElementRegistry.get_element(id) == null:
		return
	if stage != null:
		# At once, not at the end of the frame: a stage hands the drawing
		# clock back as it leaves, and the next one must take it after that.
		stage.free()
	trade = id
	stage = MoveStage.new()
	stage.name = "Stage"
	add_child(stage)
	move_child(stage, 0)
	stage.build(id, _with_visuals)
	camera = OrbitCamera.new()
	camera.name = "Camera"
	stage.add_child(camera)
	camera.current = true
	stage.set_camera(camera)
	stage.take_selected.connect(_on_take)
	stage.moved.connect(_on_moved)
	_fill_takes()
	var ids: Array[StringName] = ElementRegistry.ids()
	_trade_pick.select(ids.find(id))
	set_view(_view)
	# Open on the heavy: it is the move that shows the most of a trade.
	var first: MoveTake = stage.take_named(&"heavy")
	stage.select(first if first != null else stage.takes[0])
	frame_now()


## The point between the two that the camera circles.
static func focus_of(on: MoveStage) -> Vector3:
	var a: Vector3 = on.fighter.pos
	if on.take != null and on.take.solo:
		return Vector3(a.x, 0.98 + a.y * 0.4, a.z)
	var b: Vector3 = on.partner.pos
	var mid: Vector3 = a.lerp(b, 0.45)
	return Vector3(mid.x, 1.05 + maxf(a.y, b.y) * 0.4, mid.z)


## How far back the camera must stand to keep the fight in the picture from
## where it is looking now: both fighters, or the fighter alone in a solo
## take. Never nearer than `base`.
static func distance_for(on: MoveStage, cam: Camera3D, base: float) -> float:
	if on.take != null and on.take.solo:
		return base
	var size: Vector2 = Vector2(cam.get_viewport().get_visible_rect().size) if cam.is_inside_tree() else Vector2(16, 9)
	# The centred 16:9 area is what must hold the fight, however wide the screen.
	var aspect: float = minf(size.x / maxf(size.y, 1.0), 16.0 / 9.0)
	var half_width: float = tan(deg_to_rad(cam.fov * 0.5)) * aspect
	var focus: Vector3 = focus_of(on)
	var right: Vector3 = cam.global_transform.basis.x if cam.is_inside_tree() else Vector3.RIGHT
	var into: Vector3 = -cam.global_transform.basis.z if cam.is_inside_tree() else Vector3.FORWARD
	var need: float = base
	for f: Fighter in [on.fighter, on.partner]:
		var off: Vector3 = Vector3(f.pos.x, 1.0, f.pos.z) - focus
		# A fighter nearer the camera than the focus is wider on screen, so
		# the camera has to stand that much further back for them.
		need = maxf(need, (absf(off.dot(right)) + MARGIN * 0.5) / half_width - off.dot(into))
	return need


## Put the camera where it belongs this instant, with no easing.
func frame_now() -> void:
	camera.want_focus = focus_of(stage)
	camera.snap()
	# Twice: the first placement gives the camera the direction the second
	# one measures with.
	camera.distance = distance_for(stage, camera, _base_distance)
	camera.snap()


func set_view(index: int) -> void:
	_view = posmod(index, VIEWS.size())
	camera.view(VIEWS[_view][0])
	_base_distance = camera.distance
	for i: int in _view_buttons.size():
		_view_buttons[i].set_pressed_no_signal(i == _view)


func set_speed(index: int) -> void:
	index = clampi(index, 0, MoveStage.SPEEDS.size() - 1)
	stage.speed = MoveStage.SPEEDS[index]
	for i: int in _speed_buttons.size():
		_speed_buttons[i].set_pressed_no_signal(i == index)


func set_playing(on: bool) -> void:
	stage.playing = on
	if on and stage.tick >= stage.take.length:
		stage.restart()
	_refresh()


func set_loop(on: bool) -> void:
	stage.loop = on
	_loop.set_pressed_no_signal(on)


## Step by ticks; a drawing is Sim.POSE_TICKS of them.
func step(ticks: int) -> void:
	stage.step(ticks)
	_refresh()


func restart() -> void:
	stage.restart()
	set_playing(true)


## Stop and go to a tick of the take.
func scrub(to: int) -> void:
	stage.playing = false
	stage.seek(to)
	_refresh()


func pick_take(offset: int) -> void:
	var at: int = stage.takes.find(stage.take)
	stage.select(stage.takes[posmod(at + offset, stage.takes.size())])


func _process(delta: float) -> void:
	if stage == null or camera == null:
		return
	camera.want_focus = focus_of(stage)
	camera.distance = lerpf(camera.distance, distance_for(stage, camera, _base_distance), clampf(delta * 5.0, 0.0, 1.0))


func _unhandled_input(event: InputEvent) -> void:
	if stage == null:
		return
	if event is InputEventMouseButton:
		var click: InputEventMouseButton = event
		match click.button_index:
			MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE:
				_dragging = click.pressed
			MOUSE_BUTTON_WHEEL_UP:
				_zoom(0.9)
			MOUSE_BUTTON_WHEEL_DOWN:
				_zoom(1.0 / 0.9)
	elif event is InputEventMouseMotion and _dragging:
		camera.orbit((event as InputEventMouseMotion).relative)
	elif event is InputEventKey and (event as InputEventKey).pressed:
		var key: InputEventKey = event
		var handled: bool = true
		match key.keycode:
			KEY_SPACE:
				if not key.echo:
					set_playing(not stage.playing)
			KEY_LEFT:
				step(-(Sim.POSE_TICKS if key.shift_pressed else 1))
			KEY_RIGHT:
				step(Sim.POSE_TICKS if key.shift_pressed else 1)
			KEY_UP:
				pick_take(-1)
			KEY_DOWN:
				pick_take(1)
			KEY_1, KEY_2, KEY_3, KEY_4:
				set_speed(key.keycode - KEY_1)
			KEY_L:
				set_loop(not stage.loop)
			KEY_R:
				restart()
			KEY_C:
				set_view(_view + 1)
			KEY_TAB:
				var ids: Array[StringName] = ElementRegistry.ids()
				show_trade(ids[posmod(ids.find(trade) + (-1 if key.shift_pressed else 1), ids.size())])
			KEY_H:
				_ui.visible = not _ui.visible
			KEY_ESCAPE:
				closed.emit()
			_:
				handled = false
		if handled:
			get_viewport().set_input_as_handled()


func _zoom(factor: float) -> void:
	_base_distance = clampf(_base_distance * factor, OrbitCamera.NEAREST, OrbitCamera.FURTHEST)


func _on_take(take: MoveTake) -> void:
	for i: int in _take_buttons.size():
		_take_buttons[i].set_pressed_no_signal(stage.takes[i] == take)
	_timeline.show_take(take)
	_card_title.text = take.title
	_card_key.text = take.input
	_card_key.visible = take.input != ""
	_card_body.text = _describe(take)
	stage.playing = true
	if camera != null:
		frame_now()
	_refresh()


func _on_moved(_tick: int) -> void:
	_refresh()


func _refresh() -> void:
	if stage == null or stage.take == null or _timeline == null:
		return
	_timeline.show_tick(stage.tick)
	_play.text = "Pause" if stage.playing else "Play"
	var beat: int = stage.beat()
	var line: String = "Tick %d of %d   ·   drawing %d" % [stage.tick, stage.take.length, stage.tick / Sim.POSE_TICKS + 1]
	if beat >= 0 and beat < BEAT_NAMES.size():
		line += "   ·   " + BEAT_NAMES[beat]
	_readout.text = line


func _describe(take: MoveTake) -> String:
	var lines := PackedStringArray()
	var move: MoveData = take.move
	if move != null and move.slot != Sim.SLOT_MOBILITY:
		var total: int = move.total_ticks()
		lines.append("Gather %d, strike %d, settle %d ticks." % [move.startup, move.active, move.recovery])
		lines.append("%d ticks is %d drawings, %.2f seconds." % [total, ceili(float(total) / Sim.POSE_TICKS), total / 60.0])
		if move.damage > 0.0:
			lines.append("Damage %d%s." % [roundi(move.damage), ", breaks a guard" if move.breaks_guard else ""])
		var cost := PackedStringArray()
		if move.breath_cost > 0.0:
			cost.append("breath %d" % roundi(move.breath_cost))
		if move.focus_cost > 0.0:
			cost.append("focus %d" % roundi(move.focus_cost))
		if not cost.is_empty():
			lines.append("Costs %s." % " and ".join(cost))
	elif WHAT_IT_SHOWS.has(take.id):
		lines.append(WHAT_IT_SHOWS[take.id])
	elif move != null:
		lines.append("A burst across the floor. Costs breath %d." % roundi(move.breath_cost))
	if not take.marks.is_empty():
		var at := PackedStringArray()
		for m: int in take.marks:
			at.append(str(m))
		lines.append("Lands on tick %s." % ", ".join(at))
	lines.append("")
	lines.append(BASIS.get(trade, ""))
	if not RigFactory.ready(trade):
		lines.append("")
		lines.append("Placeholder body: this trade's own fighter is modelled but not animated yet.")
	return "\n".join(lines)


# ---- panels -----------------------------------------------------------------

func _build_ui() -> void:
	if _ui != null:
		return
	_ui = CanvasLayer.new()
	_ui.name = "Panels"
	add_child(_ui)
	# Everything sits inside a centred 16:9 area, like the match HUD, so a
	# wider screen shows more yard and the panels stay where the eye expects.
	var frame := Control.new()
	frame.set_anchors_preset(Control.PRESET_CENTER)
	frame.offset_left = -960
	frame.offset_right = 960
	frame.offset_top = -540
	frame.offset_bottom = 540
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(frame)

	# Left: what to watch.
	var left: VBoxContainer = _panel(frame, Rect2(20, 20, 336, 0))
	left.add_child(_label("MOVE VIEWER", 30))
	_trade_pick = OptionButton.new()
	_trade_pick.name = "Trade"
	_trade_pick.focus_mode = Control.FOCUS_NONE
	_trade_pick.custom_minimum_size = Vector2(0, 42)
	_trade_pick.add_theme_font_size_override(&"font_size", 20)
	for id: StringName in ElementRegistry.ids():
		var def: ElementDef = ElementRegistry.get_element(id)
		_trade_pick.add_item("%s (%s)" % [def.trade_name, def.element_name])
	_trade_pick.item_selected.connect(func(index: int) -> void: show_trade(ElementRegistry.ids()[index]))
	left.add_child(_trade_pick)
	_take_box = VBoxContainer.new()
	_take_box.name = "Takes"
	_take_box.add_theme_constant_override(&"separation", 4)
	left.add_child(_take_box)
	left.add_child(_label("Camera", 18))
	var views := GridContainer.new()
	views.columns = 2
	views.add_theme_constant_override(&"h_separation", 4)
	views.add_theme_constant_override(&"v_separation", 4)
	left.add_child(views)
	for i: int in VIEWS.size():
		var b: Button = _button(VIEWS[i][1], 17, true)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(set_view.bind(i))
		views.add_child(b)
		_view_buttons.append(b)
	var back: Button = _button("Back to the menu  (Esc)", 17)
	back.name = "Back"
	back.pressed.connect(func() -> void: closed.emit())
	left.add_child(back)

	# Right: the move's card.
	var card: VBoxContainer = _panel(frame, Rect2(1920 - 20 - 400, 20, 400, 0))
	_card_title = _label("", 26)
	_card_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	card.add_child(_card_title)
	_card_key = _label("", 20)
	_card_key.add_theme_color_override(&"font_color", Color(INK, 0.7))
	card.add_child(_card_key)
	_card_body = _label("", 18)
	_card_body.name = "Body"
	_card_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	card.add_child(_card_body)
	card.add_child(_label("Space play · arrows step · Shift a drawing\n1 to 4 speed · L loop · R restart · C camera\nDrag to turn · wheel to zoom · H hide panels", 15))

	# Bottom: the clock.
	var bar: VBoxContainer = _panel(frame, Rect2(376, 1080 - 18 - 138, 1920 - 376 - 440, 138))
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 6)
	bar.add_child(row)
	for spec: Array in [["Restart", restart], ["< Drawing", step.bind(-Sim.POSE_TICKS)], ["< Tick", step.bind(-1)]]:
		var b: Button = _button(spec[0], 18)
		b.pressed.connect(spec[1])
		row.add_child(b)
	_play = _button("Pause", 18)
	_play.name = "Play"
	_play.custom_minimum_size = Vector2(92, 40)
	_play.pressed.connect(func() -> void: set_playing(not stage.playing))
	row.add_child(_play)
	for spec: Array in [["Tick >", step.bind(1)], ["Drawing >", step.bind(Sim.POSE_TICKS)]]:
		var b: Button = _button(spec[0], 18)
		b.pressed.connect(spec[1])
		row.add_child(b)
	row.add_child(VSeparator.new())
	for i: int in MoveStage.SPEEDS.size():
		var b: Button = _button("%d%%" % roundi(MoveStage.SPEEDS[i] * 100.0), 18, true)
		b.pressed.connect(set_speed.bind(i))
		b.set_pressed_no_signal(i == 0)
		row.add_child(b)
		_speed_buttons.append(b)
	row.add_child(VSeparator.new())
	_loop = _button("Loop", 18, true)
	_loop.name = "Loop"
	_loop.set_pressed_no_signal(true)
	_loop.toggled.connect(func(on: bool) -> void: stage.loop = on)
	row.add_child(_loop)
	_timeline = MoveTimeline.new()
	_timeline.name = "Timeline"
	_timeline.scrubbed.connect(scrub)
	bar.add_child(_timeline)
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override(&"separation", 8)
	bar.add_child(foot)
	for i: int in BEAT_NAMES.size():
		var chip := ColorRect.new()
		chip.color = MoveTimeline.BEATS[i]
		chip.custom_minimum_size = Vector2(18, 18)
		chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		foot.add_child(chip)
		foot.add_child(_label(BEAT_NAMES[i], 15))
	var pip := ColorRect.new()
	pip.color = INK
	pip.custom_minimum_size = Vector2(11, 11)
	pip.pivot_offset = Vector2(5.5, 5.5)
	pip.rotation = PI / 4.0
	pip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(10, 0)
	foot.add_child(gap)
	foot.add_child(pip)
	foot.add_child(_label("a hit lands", 15))
	_readout = _label("", 18)
	_readout.name = "Readout"
	_readout.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_readout.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	foot.add_child(_readout)


func _fill_takes() -> void:
	for b: Button in _take_buttons:
		b.free()
	_take_buttons.clear()
	for take: MoveTake in stage.takes:
		var b: Button = _button(take.title, 18, true)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.pressed.connect(stage.select.bind(take))
		_take_box.add_child(b)
		_take_buttons.append(b)


## A paper panel with an ink edge, at `rect` of the 1920 by 1080 frame. A
## height of zero lets it grow to fit what is put in it.
func _panel(frame: Control, rect: Rect2) -> VBoxContainer:
	var panel := PanelContainer.new()
	var box := StyleBoxFlat.new()
	box.bg_color = Color(PAPER, 0.94)
	box.border_color = INK
	box.set_border_width_all(3)
	box.set_corner_radius_all(6)
	box.set_content_margin_all(14)
	panel.add_theme_stylebox_override(&"panel", box)
	panel.position = rect.position
	panel.custom_minimum_size = rect.size
	if rect.size.y > 0.0:
		panel.size = rect.size
	frame.add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override(&"separation", 8)
	panel.add_child(col)
	return col


func _label(text: String, size: int) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override(&"font_size", size)
	l.add_theme_color_override(&"font_color", INK)
	return l


func _button(text: String, size: int, toggle: bool = false) -> Button:
	var b := Button.new()
	b.text = text
	b.toggle_mode = toggle
	# Keys belong to the viewer, not to whichever button was clicked last.
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, 40)
	b.add_theme_font_size_override(&"font_size", size)
	for state: Array in [[&"normal", Color(INK, 0.08), INK], [&"hover", Color(INK, 0.2), INK], [&"pressed", INK, PAPER]]:
		var box := StyleBoxFlat.new()
		box.bg_color = state[1]
		box.border_color = INK
		box.set_border_width_all(2)
		box.set_corner_radius_all(4)
		box.content_margin_left = 12
		box.content_margin_right = 12
		b.add_theme_stylebox_override(state[0], box)
	b.add_theme_color_override(&"font_color", INK)
	b.add_theme_color_override(&"font_hover_color", INK)
	b.add_theme_color_override(&"font_pressed_color", PAPER)
	b.add_theme_color_override(&"font_hover_pressed_color", PAPER)
	var hover_on: StyleBoxFlat = (b.get_theme_stylebox(&"pressed") as StyleBoxFlat).duplicate()
	b.add_theme_stylebox_override(&"hover_pressed", hover_on)
	return b
