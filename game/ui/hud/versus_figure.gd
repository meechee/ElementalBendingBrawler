class_name VersusFigure
extends SubViewport
## One fighter by themselves on nothing, caught at the height of a blow and
## still moving, very slowly. For the card before a fight.

## Clip, the beat of it, how far round the camera stands (degrees; 0 is face
## on) and how high it looks from. They all face right.
const HELD: Dictionary[StringName, Array] = {
	&"earth": [&"earth_masons_three", 1.20, 38.0, -8.0],
	&"water": [&"water_running_line:2", 0.98, 38.0, -8.0],
	&"air": [&"air_bent_reed", 1.30, 42.0, -8.0],
	&"fire": [&"fire_bellows_combo", 1.15, 38.0, -8.0],
}
## Beats a second while it is shown.
const CREEPS: float = 0.12
## How far down the picture the soles are, as a share of its height.
const FEET_AT: float = 0.90
const FOV: float = 24.0
const FROM: float = 5.4

var _body: RigBody
var _clip: RigClip
var _beat: float = 1.0
var _age: float = 0.0
var _cam := Camera3D.new()


static func make(trade: StringName, nth: int, tall: int, held: Array = []) -> VersusFigure:
	if not RigFactory.ready(trade):
		return null
	var f := VersusFigure.new()
	f._build(trade, nth, tall, held if not held.is_empty() else HELD.get(trade, []))
	return f


func _build(trade: StringName, nth: int, tall: int, held: Array) -> void:
	size = Vector2i(tall, tall)
	own_world_3d = true
	transparent_bg = true
	msaa_3d = Viewport.MSAA_4X
	render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_clip = RigLibrary.clip(trade, held[0])
	_beat = held[1]
	_body = RigBody.new()
	add_child(_body)
	_body.build(trade, SeatLooks.look(trade, nth), SeatLooks.kit(trade, nth))
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 160, 0)
	add_child(sun)
	_cam.fov = FOV
	add_child(_cam)
	_cam.current = true
	var way: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(-float(held[2])))
	way = way.rotated(way.cross(Vector3.UP).normalized(), deg_to_rad(held[3]))
	# The picture is this much of the world high where they stand.
	var high: float = 2.0 * FROM * tan(deg_to_rad(FOV * 0.5))
	var middle := Vector3(0, high * (FEET_AT - 0.5), 0)
	_cam.look_at_from_position(middle + way * FROM, middle)
	_body.show_pose(_clip.sample(_beat), true)


func _ready() -> void:
	_body.set_key_light(RigBody.key_light_for(_cam))


func _process(delta: float) -> void:
	_age += minf(delta, 1.0 / 30.0)
	_body.show_pose(_clip.sample(_beat + _age * CREEPS))
