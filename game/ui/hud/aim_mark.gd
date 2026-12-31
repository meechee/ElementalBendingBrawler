class_name AimMark
extends Control
## Where the next throw goes. In the open it is four short strokes around
## the spot the aim meets; on somebody it closes in and takes the colour of
## the player's element; with the lock on it stands on its point around them.

## Strokes this far from the middle, in layout pixels: open, and on someone.
const OPEN: float = 20.0
const SHUT: float = 13.0
const STROKE: Vector2 = Vector2(15.0, 8.0)
## Past this height it is meant for somebody close: chest, not feet.
const HEIGHT: float = Fighter.CHEST + 0.15

var mine: Fighter
var hands: LocalInputSource
var camera: Camera3D
var _at: Vector3 = Vector3.INF
var _gap: float = OPEN
var _turn: float = 0.0
var _colour: Color = UiKit.PAPER


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	if mine == null or camera == null or not is_instance_valid(camera):
		return
	visible = not mine.is_knocked_out() and mine.control_enabled
	if not visible:
		_at = Vector3.INF
		return
	var held: Fighter = hands.aimed_at if hands.aimed_at != null and is_instance_valid(hands.aimed_at) else null
	var to: Vector3
	if held != null:
		to = held.get_global_transform_interpolated().origin + Vector3(0, HEIGHT, 0)
	else:
		var way: Vector2 = mine.input.aim if mine.input.aim != Vector2.ZERO else mine.facing
		var spot: Vector2 = mine.pos2() + way * LocalInputSource.MEETS_AT
		to = Vector3(spot.x, HEIGHT, spot.y)
	# It slides onto somebody rather than jumping there.
	_at = to if _at == Vector3.INF else _at.lerp(to, clampf(delta * 22.0, 0.0, 1.0))
	if camera.is_position_behind(_at):
		visible = false
		return
	var locked: bool = mine.input.squared and held != null
	_gap = lerpf(_gap, OPEN if held == null else SHUT, clampf(delta * 16.0, 0.0, 1.0))
	_turn = lerpf(_turn, PI / 4.0 if locked else 0.0, clampf(delta * 16.0, 0.0, 1.0))
	_colour = _colour.lerp(UiKit.PAPER if held == null else mine.element.badge.lightened(0.35), clampf(delta * 16.0, 0.0, 1.0))
	position = get_parent_control().get_global_transform_with_canvas().affine_inverse() * camera.unproject_position(_at)
	queue_redraw()


func _draw() -> void:
	for ink: bool in [true, false]:
		var fat: float = 3.5 if ink else 0.0
		for i: int in 4:
			var way: Vector2 = Vector2.from_angle(_turn + i * PI / 2.0)
			var across: Vector2 = way.orthogonal()
			var near: Vector2 = way * (_gap - fat)
			var far: Vector2 = way * (_gap + STROKE.x + fat)
			# A brush stroke: thick where it starts, thin where it lifts.
			draw_colored_polygon(PackedVector2Array([
				near + across * (STROKE.y * 0.5 + fat), far + across * (STROKE.y * 0.2 + fat),
				far - across * (STROKE.y * 0.2 + fat), near - across * (STROKE.y * 0.5 + fat)]),
				UiKit.INK if ink else _colour)
