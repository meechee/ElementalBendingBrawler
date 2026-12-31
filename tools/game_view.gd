class_name GameView
extends OrbitCamera
## The player's camera for a picture tool: the follow camera's plain case,
## with nothing in the way, so the move viewer's stage can be drawn from
## where a player would see it. Numbers as agreed for the premium fight:
## 4.8 m behind, 1.1 m off the right shoulder.

const BEHIND: float = 4.8
const SHOULDER: float = 1.1
const PITCH: float = 0.28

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
	var eye: Vector3 = at + right * SHOULDER - _ahead * BEHIND * cos(PITCH) \
		+ Vector3.UP * (FollowCamera.PIVOT_HEIGHT + BEHIND * sin(PITCH) + FollowCamera.LIFT)
	look_at_from_position(eye, at + _ahead * FollowCamera.LOOK_AHEAD + right * SHOULDER + Vector3.UP * FollowCamera.LOOK_HEIGHT)
	position += basis * _shake_offset
