class_name GameView
extends OrbitCamera
## The player's camera for a picture tool: the follow camera's plain case,
## with nothing in the way, so the move viewer's stage can be drawn from
## where a player would see it. Starts from the numbers agreed for the
## premium fight, 4.8 m behind and 1.1 m off the right shoulder; the tools
## can change any of them to try another.

var behind: float = 4.8
var shoulder: float = 1.1
## How far the camera looks down, in radians, and how high it is lifted.
var pitch: float = 0.28
var lift: float = FollowCamera.PIVOT_HEIGHT + FollowCamera.LIFT
var look_ahead: float = FollowCamera.LOOK_AHEAD
var look_height: float = FollowCamera.LOOK_HEIGHT

var fighter: Fighter
## The way the player is looking. It turns to the other fighter gently.
var _ahead := Vector3.ZERO


func _init() -> void:
	super()
	fov = 62.0


func _place() -> void:
	if fighter == null:
		return
	var at: Vector3 = Vector3(focus.x, 0.0, focus.z)
	var want := Vector3(fighter.facing.x, 0.0, fighter.facing.y)
	_ahead = want if _ahead == Vector3.ZERO else _ahead.slerp(want, 0.2).normalized()
	var right: Vector3 = _ahead.cross(Vector3.UP)
	var eye: Vector3 = at + right * shoulder - _ahead * behind * cos(pitch) + Vector3.UP * (lift + behind * sin(pitch))
	look_at_from_position(eye, at + _ahead * look_ahead + right * shoulder + Vector3.UP * look_height)
	position += basis * _shake_offset
