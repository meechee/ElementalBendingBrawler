class_name DuelResult
extends CanvasLayer
## After a duel: who won, the score, what each side did, and what next. It
## stands on the right, because the winner stands on the left.

signal rematch
signal other_level
signal left

const WIDE: float = 800.0
## Seconds before the buttons take a press, so a button still being mashed
## from the fight does not start another.
const DEAF: float = 0.8

var _age: float = 0.0
var _again: StripButton
var _buttons: Array[StripButton] = []


func _init() -> void:
	layer = 70


func show_result(brawl: BrawlMatch, tally: DuelTally, mine: Fighter) -> void:
	var theirs: Fighter = null
	for f: Fighter in brawl.world.fighters:
		if f != mine:
			theirs = f
	var won: bool = brawl.match_winner == mine.team
	var box := UiKit.stage()
	add_child(box)
	var sheet := ResultSheet.new()
	box.add_child(sheet)
	var x: float = 1920.0 - WIDE + 70.0
	var heading: Label = UiKit.label("YOU WIN" if won else "YOU LOSE", 104, UiKit.INK, true)
	heading.position = Vector2(x, 66)
	box.add_child(heading)
	var score: Label = UiKit.label("%d to %d against the %s" % [brawl.wins.get(mine.team, 0), brawl.wins.get(theirs.team, 0),
		theirs.display_name], 40, UiKit.DIM)
	score.position = Vector2(x + 4.0, 206)
	box.add_child(score)
	var rows: Array[PackedStringArray] = tally.rows(mine.slot)
	var table := Table.new()
	table.rows = rows
	table.names = PackedStringArray([mine.display_name, theirs.display_name])
	table.position = Vector2(x + 4.0, 296)
	table.size = Vector2(WIDE - 150.0, 56.0 * (rows.size() + 1))
	box.add_child(table)
	var col := VBoxContainer.new()
	col.position = Vector2(x - 18.0, 674)
	col.add_theme_constant_override(&"separation", 10)
	box.add_child(col)
	_again = StripButton.make("Fight again", func() -> void: _go(rematch), 64)
	for b: StripButton in [_again,
			StripButton.make("Another opponent", func() -> void: _go(other_level), 42),
			StripButton.make("Main menu", func() -> void: _go(left), 42)]:
		b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		col.add_child(b)
		_buttons.append(b)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_again.grab_focus()


func _process(delta: float) -> void:
	_age += delta


func _go(way: Signal) -> void:
	if _age >= DEAF:
		way.emit()


class ResultSheet extends Control:
	func _init() -> void:
		size = Vector2(1920, 1080)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		# On past the layout, for a screen wider than 16:9.
		for layer: int in 2:
			var points := PackedVector2Array([Vector2(3400, -400)])
			var edge: float = 1920.0 - WIDE - (26.0 if layer == 0 else 0.0)
			var steps: int = 30
			for i: int in steps + 1:
				var y: float = lerpf(-400.0, 1480.0, float(i) / steps)
				var rough: float = float(hash([i, 9]) % 100) / 100.0 - 0.5
				points.append(Vector2(edge + 60.0 - y * 0.10 + rough * (22.0 + layer * 6.0), y))
			points.append(Vector2(3400, 1480))
			draw_colored_polygon(points, UiKit.INK if layer == 0 else UiKit.PAPER)


class Table extends Control:
	var rows: Array[PackedStringArray] = []
	var names: PackedStringArray = []

	func _draw() -> void:
		var font: Font = UiKit.body_font()
		var tall: float = 56.0
		for side: int in 2:
			_right(font, names[side], size.x * (0.74 if side == 0 else 1.0), 30.0, 28, UiKit.DIM)
		for i: int in rows.size():
			var y: float = tall * (i + 1)
			draw_rect(Rect2(0, y - 12.0, size.x, 2.0), Color(UiKit.INK, 0.25))
			draw_string(font, Vector2(0, y + 28.0), rows[i][0], HORIZONTAL_ALIGNMENT_LEFT, -1, 34, UiKit.INK)
			var lead: int = rows[i][1].to_int() - rows[i][2].to_int()
			for side: int in 2:
				var better: bool = lead > 0 if side == 0 else lead < 0
				_right(UiKit.display_font() if better else font, rows[i][side + 1],
					size.x * (0.74 if side == 0 else 1.0), y + 28.0, 32, UiKit.INK if better or lead == 0 else UiKit.DIM)

	func _right(font: Font, words: String, x: float, y: float, big: int, ink: Color) -> void:
		var wide: float = font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, big).x
		draw_string(font, Vector2(x - wide, y), words, HORIZONTAL_ALIGNMENT_LEFT, -1, big, ink)
