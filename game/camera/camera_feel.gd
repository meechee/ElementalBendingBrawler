class_name CameraFeel
extends RefCounted
## The give in the third-person camera: it opens up on a run or a dash, is
## knocked by blows and draws in while a signature gathers. It only ever adds a little to what FollowCamera works
## out, and everything in it comes back to rest by itself.

## Shaking dies away this fast. What is seen is the square of it, so a light
## hit is a tick in the picture and a signature a jolt.
const CALM: float = 1.7
## It takes hold this fast: the hardest jolt in a fifteenth of a second. Before
## that the picture was somewhere else from one frame to the next.
const TAKES_HOLD: float = 15.0
const SHAKE_METRES: Vector2 = Vector2(0.095, 0.08)
## Degrees of nod, turn and roll at full strength.
const SHAKE_DEGREES: Vector3 = Vector3(0.8, 0.65, 1.7)
## Slow enough to be seen as a sway. At twice this it was a picture jumping to
## and fro by thirty pixels from one frame to the next.
const SHAKE_HERTZ: Vector2 = Vector2(7.0, 11.0)
## A blow pushes the eye along and a spring brings it back: turns a second,
## and how quickly the swinging stops (1 is without any).
const SPRING: float = 21.0
const DAMPING: float = 0.62
## Degrees the lens opens for a run and for a dash, and closes for a gather.
const RUN_WIDER: float = 5.0
const DASH_WIDER: float = 9.0
const GATHER_CLOSER: float = 6.0

## 0 to 1, how much a blow has rattled the camera.
var rattle: float = 0.0
## How much of that is in the picture by now.
var _felt: float = 0.0
var push: Vector3 = Vector3.ZERO
## Degrees added to the lens by speed, taken off by a gather and by a kick.
var wider: float = 0.0
var closer: float = 0.0
var kicked: float = 0.0
var _kick: float = 0.0
var _push_speed: Vector3 = Vector3.ZERO
var _time: float = 0.0


func shake(amount: float) -> void:
	rattle = minf(1.0, rattle + amount * 1.7)


## Knock the eye along `way`, `metres` at its furthest.
func knock(way: Vector3, metres: float) -> void:
	if way.length_squared() > 0.0001:
		_push_speed += way.normalized() * metres * SPRING * 1.9


func kick(degrees: float) -> void:
	_kick = clampf(_kick + degrees, 0.0, 9.0)


func rest() -> void:
	rattle = 0.0
	_felt = 0.0
	kicked = 0.0
	_kick = 0.0
	wider = 0.0
	closer = 0.0
	push = Vector3.ZERO
	_push_speed = Vector3.ZERO


## `haste` is how far from a walk (0) to a full run (1) the fighter goes.
func step(delta: float, haste: float, dashing: bool, gathering: bool) -> void:
	_time += delta
	rattle = maxf(0.0, rattle - delta * CALM)
	_felt = minf(rattle, _felt + delta * TAKES_HOLD)
	_kick = lerpf(_kick, 0.0, _share(9.0, delta))
	# Three frames to get there: a punch, and not a cut.
	kicked = lerpf(kicked, _kick, _share(40.0, delta))
	var open: float = DASH_WIDER if dashing else RUN_WIDER * clampf(haste, 0.0, 1.0)
	wider = lerpf(wider, open, _share(7.0 if open > wider else 3.0, delta))
	closer = lerpf(closer, GATHER_CLOSER if gathering else 0.0, _share(5.0 if gathering else 14.0, delta))
	# In small steps, or the spring winds itself up on a slow frame.
	var left: float = minf(delta, 0.1)
	while left > 0.0:
		var dt: float = minf(left, 1.0 / 120.0)
		left -= dt
		_push_speed += (-push * SPRING * SPRING - _push_speed * 2.0 * DAMPING * SPRING) * dt
		push += _push_speed * dt


## The shake as a shift of the picture, in metres right and up.
func shift() -> Vector2:
	return Vector2(_wave(0.0), _wave(2.1)) * SHAKE_METRES * _felt * _felt


## The shake as a turn, in radians: nod, turn and roll.
func tilt() -> Vector3:
	return Vector3(deg_to_rad(SHAKE_DEGREES.x) * _wave(4.4), deg_to_rad(SHAKE_DEGREES.y) * _wave(1.3),
		deg_to_rad(SHAKE_DEGREES.z) * _wave(3.2)) * _felt * _felt


## Two waves that never fall into step: rough, but without a single jump
## from one frame to the next.
func _wave(own: float) -> float:
	return 0.6 * sin(_time * TAU * SHAKE_HERTZ.x + own) + 0.4 * sin(_time * TAU * SHAKE_HERTZ.y + own * 1.7)


static func _share(rate: float, delta: float) -> float:
	return 1.0 - exp(-rate * delta)
