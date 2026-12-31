class_name OrbitCamera
extends Camera3D
## The move viewer's camera: it circles a point, and that point follows the
## fighter. Drag to turn it, wheel to move in and out. Shakes are stepped on
## the drawing clock, like the match cameras.

const NEAREST: float = 2.2
const FURTHEST: float = 22.0
## Named views: [turn in degrees, tilt in degrees, distance].
const VIEWS: Dictionary[StringName, Array] = {
	&"side": [0.0, 6.0, 5.0],
	&"three_quarter": [30.0, 8.0, 4.8],
	&"front": [72.0, 6.0, 5.0],
	&"behind": [-78.0, 22.0, 7.0],
	&"above": [0.0, 64.0, 11.0],
	# Low and close, looking a little up: the top of the wall, the awnings
	# and the sky come into the picture.
	&"low": [24.0, -3.0, 4.2],
}

## Degrees round the fight, 0 looking square on from the middle of the
## arena. Turning the positive way shows the fighter's face.
var turn: float = 0.0
var tilt: float = 7.0
var distance: float = 7.4
## What the camera circles.
var focus := Vector3.ZERO
var follow_speed: float = 6.0
## Where the focus is heading; set every frame by the viewer.
var want_focus := Vector3.ZERO
## Square-on direction, pointing from the fight towards the camera.
var home := Vector3(0, 0, 1)

## Knows which stone hides whom: the player's own camera, carried along here
## without ever being looked through itself.
var _sight: FollowCamera
var _stage: MoveStage
var _shake: float = 0.0
var _shake_drawing: int = -1
var _shake_offset := Vector3.ZERO


func _init() -> void:
	fov = 38.0
	near = 0.1
	far = 300.0


func view(view_name: StringName) -> void:
	var v: Array = VIEWS.get(view_name, VIEWS[&"side"])
	turn = v[0]
	tilt = v[1]
	distance = v[2]


func orbit(by: Vector2) -> void:
	turn = wrapf(turn - by.x * 0.3, -180.0, 180.0)
	tilt = clampf(tilt + by.y * 0.25, -4.0, 85.0)


func zoom(factor: float) -> void:
	distance = clampf(distance * factor, NEAREST, FURTHEST)


## Slowed down, a shake is a few jumps of the whole picture and nothing else,
## so there is none.
func add_shake(amount: float) -> void:
	if _stage != null and is_instance_valid(_stage) and _stage.speed < 1.0:
		return
	_shake = minf(_shake + amount, 0.5)


## Stone between this camera and whoever is on show on `stage` goes glassy, as
## it does for a player, and is gone while the camera is inside it.
func see_through_on(stage: MoveStage) -> void:
	_stage = stage
	if _sight == null:
		_sight = FollowCamera.new()
		_sight.process_mode = Node.PROCESS_MODE_DISABLED
		add_child(_sight)
		_sight.current = false
	_sight.world = stage.world
	_sight.target = stage.fighter
	_sight.stage_pair = [stage.fighter, stage.partner]


func _clear_the_view(most: float) -> void:
	if _sight == null or not is_inside_tree() or not is_instance_valid(_stage):
		return
	var stones: Dictionary[int, float] = _sight.in_the_way()
	if _stage.take == null or not _stage.take.solo:
		var before: Dictionary[int, float] = _sight.before_the_pair()
		for id: int in before:
			stones[id] = maxf(before[id], stones.get(id, 0.0))
	var eye := Vector2(global_position.x, global_position.z)
	for id: int in stones.keys():
		var stone := instance_from_id(id) as Cover
		# What a move has raised is the thing to look at: it only goes when the
		# camera is in it.
		if stone != null and stone.kind == Cover.Kind.RAISED and stone.obstacle.off(eye) > FollowCamera.CLOSE_UP.y:
			stones.erase(id)
	_sight.turn_glassy(stones, most)


## Put the camera where it belongs right now, with no easing, and still: a
## shake left over from ticks nobody saw (a take is played through once,
## unseen, to measure it) would jolt the picture as the take begins.
func snap() -> void:
	_shake = 0.0
	_shake_offset = Vector3.ZERO
	focus = want_focus
	_place()
	_clear_the_view(1.0)


func _process(delta: float) -> void:
	advance(delta)


## One frame of following and shaking. Tools that render a take a picture
## at a time call this themselves, with the time between two pictures.
func advance(delta: float) -> void:
	focus = focus.lerp(want_focus, clampf(delta * follow_speed, 0.0, 1.0))
	var d: int = Stepped.drawing()
	if d != _shake_drawing:
		_shake_drawing = d
		_shake_offset = Vector3(DrawnFx.rnd(d, 1) - 0.5, DrawnFx.rnd(d, 2) - 0.5, 0.0) * _shake
		_shake *= 0.55
		if _shake < 0.004:
			_shake = 0.0
	_place()
	_clear_the_view(delta * FollowCamera.GLASS_SPEED)


func _place() -> void:
	var side: Vector3 = home.cross(Vector3.UP).normalized()
	var flat: Vector3 = home.rotated(Vector3.UP, deg_to_rad(turn))
	var offset: Vector3 = flat * cos(deg_to_rad(tilt)) + Vector3.UP * sin(deg_to_rad(tilt))
	var at: Vector3 = focus + offset * distance
	# Never under the floor.
	at.y = maxf(at.y, 0.25)
	look_at_from_position(at, focus)
	position += basis * _shake_offset
