class_name RigMotion
extends RefCounted
## Turns "what the fighter is doing" into one body that never stops moving.
## FighterRig says which clip is playing and how the fighter is travelling;
## this joins it all up, one tick at a time:
##
## - A clip starts from the pose the body is in and the speed it is moving at
##   (RigTrack), so a blow grows out of a run or out of the blow before it.
## - Coming out of a clip, the difference to the stance or the run fades
##   while keeping its speed: hips first, hands last. (The technique is
##   inertialisation: D. Bollo, "Inertialization: High-Performance Animation
##   Transitions in Gears of War", GDC 2018.)
## - The legs belong to RigFeet, which plants them on the floor. They carry
##   whatever the arms are doing: a stone can be thrown over a running stride.
## - The whole body leans into a start, a stop and a turn, the hips face the
##   way it is going, and the head looks where the player looks.
##
## It runs on the simulation's ticks and uses nothing but what it is given,
## so the same fight always moves the same way. The screen shows the moment
## between two ticks (RigBody.draw).

## Ticks for each part to lose half of the difference to a new source.
const FADE: Dictionary[int, float] = {
	RigPose.HIP: 3.6, RigPose.HIP_ROT: 3.4, RigPose.TRUNK: 4.2, RigPose.LOOK: 3.0,
	RigPose.HAND_L: 5.4, RigPose.HAND_R: 5.0, RigPose.REACH: 5.0, RigPose.ELBOW_L: 5.0, RigPose.ELBOW_R: 5.0,
	RigPose.AIM_L: 4.6, RigPose.AIM_R: 4.6, RigPose.FACE_L: 4.6, RigPose.FACE_R: 4.6,
	RigPose.FOOT_L: 2.6, RigPose.FOOT_R: 2.6, RigPose.STEP_L: 2.6, RigPose.STEP_R: 2.6, RigPose.KNEE_L: 4.0, RigPose.KNEE_R: 4.0,
}
const FADE_REST: float = 2.0
## Share of its speed an arm keeps that goes limp in the middle of a blow.
const SPENT: float = 0.55
const ARMS: Array[int] = [
	RigPose.HAND_L, RigPose.HAND_R, RigPose.REACH, RigPose.ELBOW_L, RigPose.ELBOW_R,
	RigPose.AIM_L, RigPose.AIM_R, RigPose.FACE_L, RigPose.FACE_R,
]
## Degrees the hips can turn away from the chest to face the way they go.
const HIPS_MOST: float = 76.0
## Past this many degrees off the front the legs go backwards instead, and
## they turn round again once it is back under the second number.
const BACKWARDS: float = 116.0
const FORWARDS: float = 84.0
## Degrees of lean for each metre a second, each second, of speeding up,
## slowing down and turning, and the most there is of it.
const LEAN_GO: float = 0.42
const LEAN_STOP: float = 0.36
const LEAN_TURN: float = 0.80
const LEAN_MOST: float = 17.0
## What a blow does to the body it lands on, for each point of damage: how
## fast it bends away from it (degrees a tick) and how far the hips are
## knocked (metres a tick), and the most of it.
const JOLT_BEND: float = 0.62
const JOLT_TURN: float = 1.1
const JOLT_HIP: float = 0.0032
const JOLT_MOST: float = 16.0
## Ticks the body takes to turn half of the way it still has to go, and in a
## clip.
const TURN_FREE: float = 3.3
const TURN_BLOW: float = 1.9
## Degrees a tick, each tick, that a turning body picks up or loses, and how
## far round in one tick is no turning any more but being faced elsewhere.
const GATHERS: float = 5.0
const SNAPPED: float = 17.0
## Metres no move goes in a tick: whoever is that much further on has been
## put there.
const ELSEWHERE: float = 3.0
## Metres a tick a body is moved off a wall at most, and the share of the way
## back it takes each tick once there is room again.
const OFF_THE_WALL: float = 0.3
const BACK_AGAIN: float = 0.14
## Metres the feet stay behind when a blow bumps the body off the floor.
const HANG: float = 0.12
## Metres the hips may give so that both feet stay on the floor.
const SAG: float = 0.04
## How hard a knee or an elbow is drawn to where it should be, against 1 for
## where it is.
const JOINT_PULL: float = 0.7
## Metres the toes of a leg that has run out can be dragged before they go.
const DRAG: float = 0.06
## The most the hips go down for a foot that is still on its way (metres).
const REACH_DOWN: float = 0.07

# What FighterRig sets before each tick.
var at := Vector3.ZERO
var facing: float = 0.0
var vel := Vector3.ZERO
## World heading, degrees, of what the player is looking at.
var gaze: float = 0.0
## How much the head follows it, 0 to 1.
var gazing: float = 0.0
## The legs may walk under whatever the arms do.
var legs_free: bool = true
## The feet slide with the body: a skid, a shove, a dash.
var sliding: bool = false
## Slid along by a dash or a shove, both feet at once, not stepping.
var skating: bool = false
## Bumped off the floor by a blow and taking it as if standing.
var hopping: bool = false
## Thrown, with nothing under it to hold on to.
var adrift: bool = false
## World metres the body has to be moved over so that nothing of it is inside a
## wall or a stone (see FighterRig._make_room).
var room := Vector3.ZERO
## Close to beaten, 0 to 1: the breath goes hard and the shoulders hang.
var weary: float = 0.0
var size: float = 1.0
## Ticks into the clip that is playing.
var clip_at: float = 0.0

# What comes out.
var row := PackedVector3Array()
var row_was := PackedVector3Array()
var root := Transform3D.IDENTITY
var root_was := Transform3D.IDENTITY
## The hands' drawings and the face.
var worn := RigPose.new()
## True on a tick that has nothing to do with the one before.
var cut: bool = true
var feet: RigFeet

var _idle: RigTrack
var _run: RigTrack
var _track: RigTrack
var _core := PackedVector3Array()
var _core_was := PackedVector3Array()
## What is left of the difference to the last source, and how fast it goes.
var _slip := PackedVector3Array()
var _slip_speed := PackedVector3Array()
var _slipping: bool = false
## Something new begins on the next tick, and how the body was moving.
var _joins: bool = false
var _going := PackedVector3Array()
var _clock: float = 0.0
var _go: float = 0.0
var _go_speed: float = 0.0
var _hips: float = 0.0
var _hips_speed: float = 0.0
var _backing: bool = false
var _back: float = 0.0
var _side: float = 0.0
var _yaw: float = 0.0
var _yaw_left: float = 0.0
var _yaw_speed: float = 0.0
var _turns_in: float = TURN_BLOW
var _facing_was: float = 0.0
var _pace_round: float = 0.0
var _vel_was := Vector3.ZERO
## x forwards, y to the right, degrees.
var _lean := Vector2.ZERO
var _lean_speed := Vector2.ZERO
var _look: float = 0.0
var _look_speed: float = 0.0
## How far a blow thrown on the move has the hips down or up.
var _dip: float = 0.0
var _dip_speed: float = 0.0
var _sink: float = 0.0
var _sink_speed: float = 0.0
var _at_was := Vector3.ZERO
var _behind := Vector3.ZERO
var _behind_speed := Vector3.ZERO
var _aside := Vector3.ZERO
## What is left of the last blow: x forwards and z to the right are degrees of
## bend, y is degrees of twist to the left.
var _jolt := Vector3.ZERO
var _jolt_speed := Vector3.ZERO
var _shoved := Vector3.ZERO
var _shoved_speed := Vector3.ZERO
## Ticks it has been adrift.
var _aloft: float = 0.0
var _breath: float = 0.0
var _worn_out: float = 0.0
## Where the knees and the elbows are, left and right, from the hip or the
## shoulder they hang on.
var _joints: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]


func _init(trade: StringName) -> void:
	_idle = RigTrack.lay(RigLibrary.clip(trade, &"idle"))
	_run = RigTrack.lay(RigLibrary.clip(trade, &"run"))
	feet = RigFeet.new(RigLibrary.stride(trade))
	place(Vector3.ZERO, 0.0)


## Put the body somewhere at once, standing, with nothing remembered.
func place(where: Vector3, heading: float) -> void:
	at = where
	facing = heading
	_yaw = heading
	_yaw_left = 0.0
	_yaw_speed = 0.0
	_turns_in = TURN_BLOW
	_facing_was = heading
	_pace_round = 0.0
	vel = Vector3.ZERO
	_vel_was = Vector3.ZERO
	_track = null
	_slip = _blank()
	_slip_speed = _blank()
	_slipping = false
	_joins = false
	_going = _blank()
	_go = 0.0
	_go_speed = 0.0
	_hips = 0.0
	_hips_speed = 0.0
	_backing = false
	_back = 0.0
	_side = 0.0
	_lean = Vector2.ZERO
	_lean_speed = Vector2.ZERO
	_look = 0.0
	_look_speed = 0.0
	_sink = 0.0
	_sink_speed = 0.0
	_at_was = where
	_behind = Vector3.ZERO
	_behind_speed = Vector3.ZERO
	room = Vector3.ZERO
	_aside = Vector3.ZERO
	_jolt = Vector3.ZERO
	_jolt_speed = Vector3.ZERO
	_shoved = Vector3.ZERO
	_shoved_speed = Vector3.ZERO
	_clock = 0.0
	root = _stand_at()
	root_was = root
	_core = _idle.row(0.0)
	_core_was = _core
	row = _core.duplicate()
	row_was = row
	feet.put(_spots(row), _toes(row), _heels(row))
	worn = RigPose.make({}, _idle.pose(0.0))
	cut = true


static func _blank() -> PackedVector3Array:
	var b := PackedVector3Array()
	b.resize(RigPose.ROW)
	return b


## Start a clip from wherever the body is. `at_once` drops the body straight
## into the first key instead: the opening of a scene.
## `carry` is speed the hips bring with them though the fighter has stopped,
## world metres a tick: a landing.
## `limp` are parts that are not going anywhere of their own, such as the arms
## of someone who is hit: they go on the way they were going and are only then
## drawn along.
## `struck`: see RigTrack.lay.
func play(clip: RigClip, timing: Vector3i = Vector3i(10, 3, 12), scale: float = 1.0, at_once: bool = false, carry := Vector3.ZERO, begun: float = 0.0, loose: bool = false, limp: Array[int] = [], struck: float = 0.0) -> void:
	clip_at = begun
	_joins = false
	_unwind(_blank())
	feet.let_go()
	if at_once:
		_track = RigTrack.lay(clip, timing, scale)
		cut = true
	elif begun > 0.0 or loose:
		# A move that turns into something else part way is picked up where it
		# is. The way there from the body's pose is let go of, not stitched in:
		# the clip's own first key is already behind it.
		_track = RigTrack.lay(clip, timing, scale)
		_unwind(_track.row(begun))
		_join()
		return
	else:
		var from: PackedVector3Array = _core.duplicate()
		var speed: PackedVector3Array = _blank()
		for i: int in RigPose.ROW:
			speed[i] = (_core[i] - _core_was[i]) * 0.85
		for i: int in [RigPose.FOOT_L, RigPose.FOOT_R, RigPose.STEP_L, RigPose.STEP_R]:
			from[i] = row[i]
			speed[i] = Vector3.ZERO
		speed[RigPose.HIP] += _flip(root.basis.inverse() * carry)
		_slip = _blank()
		_slip_speed = _blank()
		_slipping = not limp.is_empty()
		if _slipping:
			var first: PackedVector3Array = (clip.keys[0]["pose"] as RigPose).row()
			for i: int in limp:
				_slip[i] = _core[i] - first[i]
				_slip_speed[i] = (_core[i] - _core_was[i]) * SPENT
				from[i] = first[i]
				speed[i] = Vector3.ZERO
				if i == RigPose.HAND_L or i == RigPose.HAND_R:
					_slip[i] = _swung(i - RigPose.HAND_L, first, _core)
					_slip_speed[i] = _turned(_core_was[i], _core[i]) * SPENT
		_track = RigTrack.lay(clip, timing, scale, from, speed, RigPose.make({}, worn), struck, absf(wrapf(facing - _yaw, -180.0, 180.0)))
		return
	_slip = _blank()
	_slip_speed = _blank()
	_slipping = false


## Let go of the clip: back to standing or running.
func release() -> void:
	if _track == null:
		return
	_track = null
	_unwind(_free_row())
	_join()


## What comes next is joined on to what the body is doing now, on the next
## tick: only then is it known what a run or a stop makes of it.
func _join() -> void:
	_joins = true
	_slipping = false
	for i: int in RigPose.ROW:
		_going[i] = _core[i] - _core_was[i]
	for h: int in 2:
		_going[RigPose.HAND_L + h] = _turned(_core_was[RigPose.HAND_L + h], _core[RigPose.HAND_L + h])


## The body goes on from where it is and how fast it moves, and what is
## between that and `next`, which moves at next - last, fades. The feet have
## their own way of getting from one thing to another: RigFeet.
func _slide_into(next: PackedVector3Array, last: PackedVector3Array) -> void:
	_joins = false
	for i: int in RigPose.ROW:
		_slip[i] = _core_was[i] - last[i]
		_slip_speed[i] = _going[i] - (next[i] - last[i])
	for i: int in [RigPose.FOOT_L, RigPose.FOOT_R, RigPose.STEP_L, RigPose.STEP_R]:
		_slip[i] = Vector3.ZERO
		_slip_speed[i] = Vector3.ZERO
	for h: int in 2:
		var i: int = RigPose.HAND_L + h
		_slip[i] = _swung(h, last, _core_was)
		_slip_speed[i] = _going[i] - _turned(last[i], next[i])
	_slipping = true


## For a hand what is left is a swing round the shoulder: an axis, as long as
## the angle in radians.
static func _swung(h: int, from: PackedVector3Array, to: PackedVector3Array) -> Vector3:
	var i: int = RigPose.HAND_L + h
	return RigPose.swung(from[i], to[i], RigPose.half_way(from[i], to[i], RigPose.easy(from, h) + RigPose.easy(to, h)))


static func _turned(was: Vector3, now: Vector3) -> Vector3:
	return was.normalized().cross(now.normalized())


## A spin ends facing the way it began, whole circles away in numbers. Forget
## the whole circles, or the body would turn all the way back. `to` is the row
## it goes on to.
func _unwind(to: PackedVector3Array) -> void:
	for i: int in [RigPose.TURN, RigPose.HIP_ROT, RigPose.LOOK, RigPose.STEP_L, RigPose.STEP_R]:
		var axis: int = Vector3.AXIS_X if i == RigPose.TURN else Vector3.AXIS_Y
		var circles: float = roundf((_core[i][axis] - to[i][axis]) / 360.0) * 360.0
		if circles != 0.0:
			_core[i][axis] -= circles
			_core_was[i][axis] -= circles
			row[i][axis] -= circles
			row_was[i][axis] -= circles


## A blow lands: `way` is the world direction it pushes in, `power` its damage
## and `side` the shoulder it lands on, from -1 for the left to 1 for the
## right. The body gives away from it on top of whatever it is doing, and
## springs back.
func jolt(way: Vector3, power: float, side: float = 0.0) -> void:
	var turned: float = deg_to_rad(_yaw)
	var ahead := Vector3(-sin(turned), 0.0, -cos(turned))
	var right := Vector3(cos(turned), 0.0, -sin(turned))
	var flat := Vector3(way.x, 0.0, way.z).normalized()
	var hard: float = minf(power, JOLT_MOST)
	var along: float = flat.dot(ahead)
	var across: float = flat.dot(right)
	# From the side it turns the shoulders, and from the front the shoulder it
	# lands on is the one that goes back.
	_jolt_speed += Vector3(along, -across * 0.8 + along * side * JOLT_TURN, across - absf(along) * side * 0.3) * hard * JOLT_BEND
	_shoved_speed += Vector3(across, -0.35, along) * hard * JOLT_HIP


## The floor comes back at `speed` metres a second after a hop: the hips keep
## going, the legs give, and the chest folds over them a little.
func drop(speed: float) -> void:
	_shoved_speed.y -= speed * Sim.DT
	_jolt_speed.x += speed * 0.9


func playing() -> RigClip:
	return _track.clip if _track != null else null


## The body is still being seen on its way to where the rules have put it,
## and the feet go along with it.
func catching_up() -> bool:
	return _behind.length_squared() > 0.0004


func clip_length() -> float:
	return _track.length if _track != null else 0.0


## How far into a run the body is, 0 to 1.
func pace() -> float:
	return _go


func tick() -> void:
	if (at - _at_was).length() > ELSEWHERE:
		_put_down_here()
	row_was = row
	root_was = root
	_core_was = _core
	_clock += 1.0
	_turn()
	_catch_up()
	_step_aside()
	root = _stand_at()
	var flat := Vector3(vel.x, 0.0, vel.z)
	var speed: float = flat.length()
	var on_floor: bool = at.y < 0.05
	var walks: bool = legs_free and not sliding and on_floor and speed > (0.4 if feet.walking else 0.9)
	var want: float = smoothstep(0.7, 3.8, speed) if legs_free and not sliding else 0.0
	_go = _ease_to(_go, _go_speed, want, 2.2 if want > _go else 3.6)
	_go_speed = _sprung
	_steer(flat, speed, walks)

	var out: PackedVector3Array
	var last: PackedVector3Array
	var face: RigPose
	if _track == null:
		out = _free_row()
		last = out
		face = _free_words()
		_dip = 0.0
		_dip_speed = 0.0
	else:
		out = _track.row(clip_at)
		face = _track.grips(clip_at)
		if _joins:
			last = _track.row(maxf(clip_at - 1.0, 0.0))
		if _go > 0.01:
			if _joins:
				_carry_on_legs(last)
			_feel_dip(out)
			_carry_on_legs(out)
	if _joins:
		_slide_into(out, last)
	_tumble(out)
	_fade(out)
	_core = out.duplicate()
	_place_feet(out, walks, on_floor)
	if hopping and at.y > 0.0:
		_hang_feet(out)
	if _track != null:
		worn.expression = _track.face(clip_at).expression
	else:
		worn.expression = face.expression
	worn.grip_l = face.grip_l
	worn.grip_r = face.grip_r
	_breathe(out)
	_lean_over(out, flat, on_floor)
	_give(out)
	_look_round(out)
	_fit_hips(out)
	_bend_well(out)
	row = out
	_vel_was = vel
	if cut:
		row_was = row
		root_was = root


## After a cut has been shown.
func seen() -> void:
	cut = false


## A new round puts everyone back where they started. Nobody walks there, and
## the feet are not left behind.
func _put_down_here() -> void:
	if _track == null:
		place(at, facing)
		return
	cut = true
	_slipping = false
	_joins = false
	_at_was = at
	_behind = Vector3.ZERO
	_behind_speed = Vector3.ZERO
	room = Vector3.ZERO
	_aside = Vector3.ZERO
	_yaw_left = 0.0
	_yaw_speed = 0.0
	_pace_round = 0.0
	_facing_was = facing


## The row to show some way between the last tick and this one.
func between(part: float) -> PackedVector3Array:
	if part >= 1.0 or row_was.size() != row.size():
		return row
	var out := PackedVector3Array()
	out.resize(RigPose.ROW)
	for i: int in RigPose.ROW:
		out[i] = row_was[i].lerp(row[i], part)
	return out


# ---- where the body is --------------------------------------------------------

func _stand_at() -> Transform3D:
	return Transform3D(Basis(Vector3.UP, deg_to_rad(_yaw)).scaled(Vector3.ONE * size), at + _behind + _aside)


## Pushed out of a wall or off a rising stone, a fighter is somewhere else
## from one tick to the next. The body is seen getting there.
func _catch_up() -> void:
	var moved: Vector3 = at - _at_was
	var skipped: Vector3 = moved - vel * Sim.DT
	# A dash or a stop changes speed on one tick. That is not a skip.
	if (moved - _vel_was * Sim.DT).length() < skipped.length():
		skipped = moved - _vel_was * Sim.DT
	_at_was = at
	if not cut and skipped.length() > 0.09:
		_behind -= skipped
	var y: float = 1.3862944 / 2.4
	var e: float = exp(-y)
	var j: Vector3 = _behind_speed + _behind * y
	_behind = (_behind + j) * e
	_behind_speed = (_behind_speed - j * y) * e


## Off the wall as fast as it is run into, and back under them in their own
## time.
func _step_aside() -> void:
	if room.dot(_aside) >= _aside.length_squared():
		_aside = _aside.move_toward(room, OFF_THE_WALL)
	else:
		_aside += (room - _aside).limit_length(maxf((room - _aside).length() * BACK_AGAIN, 0.004))


## How far it has been moved over.
func aside() -> Vector3:
	return _aside


## The rules turn a fighter to the aim in one tick. The body is seen swinging
## round to it, fast at first, and faster still when there is a blow to throw
## that way. Turning on and on it just follows, but a body has weight: it
## takes a moment to get up to that pace, and another to stop.
func _turn() -> void:
	var step: float = wrapf(facing - _facing_was, -180.0, 180.0)
	_facing_was = facing
	_pace_round = move_toward(_pace_round, step, GATHERS) if absf(step) < SNAPPED else 0.0
	_yaw_left = wrapf(_yaw_left - (step - _pace_round), -180.0, 180.0)
	if absf(step) >= SNAPPED:
		# Right round takes longer than a quarter, but a blow is on its way.
		_turns_in = lerpf(TURN_BLOW, TURN_FREE, smoothstep(50.0, 170.0, absf(_yaw_left)))
	_yaw_left = _ease_to(_yaw_left, _yaw_speed, 0.0, TURN_FREE if _track == null else _turns_in)
	_yaw_speed = _sprung
	_yaw = facing + _yaw_left


# ---- standing, walking, running -------------------------------------------------

## Which way the hips face, and whether the legs go forwards or backwards.
func _steer(flat: Vector3, speed: float, walks: bool) -> void:
	var to: float = 0.0
	var side: float = 0.0
	if walks and speed > 0.4:
		var off: float = wrapf(rad_to_deg(atan2(-flat.x, -flat.z)) - _yaw, -180.0, 180.0)
		if _backing and absf(off) < FORWARDS:
			_backing = false
		elif not _backing and absf(off) > BACKWARDS:
			_backing = true
		to = clampf(wrapf(off + 180.0, -180.0, 180.0) if _backing else off, -HIPS_MOST, HIPS_MOST)
		side = smoothstep(24.0, 82.0, absf(off))
	_hips = _ease_to(_hips, _hips_speed, to, 2.6)
	_hips_speed = _sprung
	_back = move_toward(_back, 1.0 if _backing else 0.0, 0.14)
	_side = move_toward(_side, side, 0.10)


## Standing and running are one thing here, mixed by speed.
func _free_row() -> PackedVector3Array:
	var still: PackedVector3Array = _idle.row(_clock)
	if _go < 0.004:
		return still
	var run: PackedVector3Array = _run.row(feet.phase * _run.loop)
	# Going sideways or backwards the hands stay up towards the aim.
	var arms: float = _go * (1.0 - 0.8 * _side)
	for i: int in RigPose.ROW:
		var share: float = _go
		if i >= RigPose.HAND_L and i <= RigPose.ELBOW_R or i == RigPose.REACH:
			share = arms
		if i == RigPose.HAND_L or i == RigPose.HAND_R:
			still[i] = RigPose.swing(still[i], run[i], RigPose.half_way(still[i], run[i], RigPose.easy(run, i - RigPose.HAND_L)), share)
		else:
			still[i] = still[i].lerp(run[i], share)
	still[RigPose.HIP_ROT].y += _hips
	still[RigPose.TRUNK].y -= _hips * 0.86
	return still


func _free_words() -> RigPose:
	return _run.grips(feet.phase * _run.loop) if _go * (1.0 - 0.8 * _side) > 0.5 else _idle.grips(_clock)


## What the blow does to the hips' height is still felt over the stride, once
## the clip is on its way to it.
func _feel_dip(of: PackedVector3Array) -> void:
	var stands: float = _idle.row(_clock)[RigPose.HIP].y
	var felt: float = clampf(of[RigPose.HIP].y - stands, -0.06, 0.06) * 0.5 * smoothstep(1.0, 6.0, clip_at)
	_dip = _ease_to(_dip, _dip_speed, felt, 2.0)
	_dip_speed = _sprung


## The arms and the chest do what the clip says; the hips and legs run on.
func _carry_on_legs(out: PackedVector3Array) -> void:
	var run: PackedVector3Array = _run.row(feet.phase * _run.loop)
	var chest: Vector3 = out[RigPose.HIP_ROT] + out[RigPose.TRUNK]
	var hip: Vector3 = run[RigPose.HIP]
	hip.y += _dip
	var turned: Vector3 = run[RigPose.HIP_ROT]
	turned.y = turned.y * 0.6 + _hips + clampf(chest.y, -60.0, 60.0) * 0.25
	out[RigPose.HIP] = out[RigPose.HIP].lerp(hip, _go)
	out[RigPose.HIP_ROT] = out[RigPose.HIP_ROT].lerp(turned, _go)
	var left: Vector3 = chest - out[RigPose.HIP_ROT]
	out[RigPose.TRUNK] = out[RigPose.TRUNK].lerp(Vector3(clampf(left.x, -30.0, 40.0), clampf(left.y, -74.0, 74.0), clampf(left.z, -20.0, 20.0)), _go)
	for i: int in [RigPose.KNEE_L, RigPose.KNEE_R]:
		out[i] = out[i].lerp(run[i], _go)


# ---- feet -------------------------------------------------------------------------

func _place_feet(out: PackedVector3Array, walks: bool, on_floor: bool) -> void:
	var clip_has_them: bool = _track != null and not walks and (not legs_free or clip_at < _track.length or not on_floor)
	feet.carry(root.origin - root_was.origin)
	if clip_has_them and cut:
		feet.put(_spots(out), _toes(out), _heels(out))
	elif clip_has_them:
		feet.follow(_spots(out), _toes(out), _heels(out), vel, skating or not on_floor)
	elif walks:
		# Where the hips are about to be: what the pose says, with the lean and
		# the breath of a moment ago, not yet sunk for the sake of the legs.
		var hung: PackedVector3Array = out.duplicate()
		for i: int in [RigPose.HIP, RigPose.HIP_ROT]:
			hung[i] += row[i] - _core_was[i]
		hung[RigPose.HIP].y += maxf(_sink, 0.0)
		var tops: Array[Vector3] = []
		for i: int in 2:
			var top: Vector2 = RigPose.leg_top(hung, i)
			tops.append(_ground(hung) * Vector3(top.x, 0.0, -top.y))
		feet.walk(at, vel, _yaw + _hips, _back, _go < 0.12, tops, hung[RigPose.HIP].y - SAG, size)
		for i: int in [RigPose.KNEE_L, RigPose.KNEE_R]:
			out[i] = out[i] * (1.0 - _go)
	else:
		if sliding:
			feet.drag(Vector3(vel.x, 0.0, vel.z) * Sim.DT)
		var marks: Array[Vector3] = _spots(out)
		for i: int in 2:
			marks[i].y = 0.0
		feet.stand(marks, _toes(out))
	var back: Transform3D = _ground(out).affine_inverse()
	for i: int in 2:
		var f: RigFeet.Foot = feet.feet[i]
		out[RigPose.FOOT_L + i] = _flip(back * f.at)
		out[RigPose.STEP_L + i] = Vector3(f.heel, wrapf(f.yaw - _yaw - out[RigPose.TURN].x, -180.0, 180.0), out[RigPose.STEP_L + i].z if clip_has_them else 0.0)
		if not clip_has_them:
			continue
		if f.led:
			_keep_up(out, i, f)
			continue
		if not f.planted:
			continue
		# A leg left behind goes up on its toes. When that is not enough
		# either, the toes are dragged and the foot has to come along.
		f.heel = maxf(f.heel, minf(f.heel + 26.0, minf(46.0, RigPose.short(out, i) * 420.0)))
		out[RigPose.STEP_L + i].x = f.heel
		var top: Vector2 = RigPose.leg_top(out, i)
		var spot: Vector3 = out[RigPose.FOOT_L + i]
		var out_from: Vector2 = Vector2(spot.x, spot.z) - top
		var most: float = RigPose.reach_out(out[RigPose.HIP].y - SAG, f.heel)
		f.strained = out_from.length() > most
		# At a walk the toes give a little. A body that is driven on fast
		# would only drag them, so they leave the floor at once.
		if out_from.length() > most + maxf(0.0, DRAG - Vector2(vel.x, vel.z).length() * Sim.DT * 0.35):
			f.pick_up()
			f.span = 6.0
		elif f.strained:
			out_from = top + out_from.limit_length(most)
			out[RigPose.FOOT_L + i] = Vector3(out_from.x, spot.y, out_from.y)
			f.at = _ground(out) * _flip(out[RigPose.FOOT_L + i])


## A foot that is still on its way to where a clip has it comes along once
## the leg runs out, up on its toes. A dash leaves at 30 m/s, and the hips
## used to go down on one knee for the foot it left behind.
func _keep_up(out: PackedVector3Array, i: int, f: RigFeet.Foot) -> void:
	if f.off.length() < 0.02:
		return
	var left: Vector3 = out[RigPose.FOOT_L + i]
	var own: Vector3 = _flip(_ground(out).affine_inverse() * (f.at - f.off))
	out[RigPose.FOOT_L + i] = own
	var most: float = maxf(RigPose.short(out, i), SAG)
	out[RigPose.FOOT_L + i] = left
	if RigPose.short(out, i) <= most:
		return
	f.heel = maxf(f.heel, 30.0)
	out[RigPose.STEP_L + i].x = f.heel
	# As far back from its own place as the leg allows.
	var share: float = 0.0
	for k: int in 5:
		var more: float = share + pow(0.5, k + 1)
		out[RigPose.FOOT_L + i] = own.lerp(left, more)
		if RigPose.short(out, i) <= most:
			share = more
	out[RigPose.FOOT_L + i] = own.lerp(left, share)
	f.at += f.off * (share - 1.0)
	f.off *= share


## The feet are the last to leave the floor, toes down, and the first back.
func _hang_feet(out: PackedVector3Array) -> void:
	for i: int in 2:
		out[RigPose.FOOT_L + i].y -= minf(at.y, HANG)
		out[RigPose.STEP_L + i].x += 34.0 * smoothstep(0.0, HANG, at.y)


## Where a pose stands in the world, with its own turn on the spot.
func _ground(out: PackedVector3Array) -> Transform3D:
	return root * Transform3D(Basis(Vector3.UP, deg_to_rad(out[RigPose.TURN].x)), Vector3.ZERO)


## Where a pose has its feet, in the world: the soles, which way the toes
## point, and how far each heel is up.
func _spots(out: PackedVector3Array) -> Array[Vector3]:
	var ground: Transform3D = _ground(out)
	return [ground * _flip(out[RigPose.FOOT_L]), ground * _flip(out[RigPose.FOOT_R])]


func _toes(out: PackedVector3Array) -> PackedFloat32Array:
	var front: float = _yaw + out[RigPose.TURN].x
	return PackedFloat32Array([front + out[RigPose.STEP_L].y, front + out[RigPose.STEP_R].y])


static func _heels(out: PackedVector3Array) -> PackedFloat32Array:
	return PackedFloat32Array([out[RigPose.STEP_L].x, out[RigPose.STEP_R].x])


static func _flip(v: Vector3) -> Vector3:
	return Vector3(v.x, v.y, -v.z)


## Sink far enough for both legs to reach the floor they stand on: at once
## when they need it, and back up slowly.
func _fit_hips(out: PackedVector3Array) -> void:
	var need: float = 0.0
	for i: int in 2:
		var f: RigFeet.Foot = feet.feet[i]
		# A foot on its way down asks for little: if it cannot be reached the
		# leg points at it, and the body does not go down on its knees for it.
		var least: float = RigPose.short(out, i)
		need = maxf(need, (least if f.planted or f.led else minf(least, REACH_DOWN)) * f.bears())
	_sink = _ease_to(_sink, _sink_speed, need, 0.8 if need > _sink else 3.0)
	_sink_speed = _sprung
	if _sink < need * 0.9:
		_sink = need * 0.9
	out[RigPose.HIP].y -= maxf(_sink, 0.0)


## Which way each knee and each elbow goes, kept from one tick to the next.
## The pose says where they should point; when the limb itself comes to point
## that way, that says nothing any more, and they would jump from one side to
## the other.
func _bend_well(out: PackedVector3Array) -> void:
	for i: int in 2:
		var top: Vector2 = RigPose.leg_top(out, i)
		var heel: float = deg_to_rad(clampf(out[RigPose.STEP_L + i].x, 0.0, 70.0))
		var foot: Vector3 = out[RigPose.FOOT_L + i]
		var leg := Vector3(foot.x - top.x, foot.y + RigPose.ANKLE + RigPose.BALL * sin(heel) - out[RigPose.HIP].y, foot.z - top.y)
		out[RigPose.KNEE_L + i] = _bend(i, leg, RigPose.LEG, RigSolver.knee_way(out[RigPose.STEP_L + i].y, out[RigPose.HIP_ROT], out[RigPose.KNEE_L + i]))
		out[RigPose.ELBOW_L + i] = _bend(2 + i, out[RigPose.HAND_L + i], RigSolver.ARM, out[RigPose.ELBOW_L + i])


## The joint in the middle of a limb is drawn to where it should be from
## where it was. The more of its place the limb itself decides, the less there
## is to hold on to, and the more freely it goes.
func _bend(which: int, limb: Vector3, whole: float, to: Vector3) -> Vector3:
	var along: Vector3 = limb.normalized() if limb.length_squared() > 0.0001 else Vector3.DOWN
	var want: Vector3 = to.normalized()
	want -= along * want.dot(along)
	var way: Vector3 = want
	if not cut:
		var was: Vector3 = _joints[which] / (whole * 0.5)
		way = was - along * was.dot(along) + want * JOINT_PULL
	if way.length_squared() < 0.0001:
		way = want if want.length_squared() > 0.0001 else along.cross(Vector3.RIGHT if absf(along.x) < 0.9 else Vector3.UP)
	way = way.normalized()
	var out: float = minf(limb.length(), whole * 0.999) * 0.5
	_joints[which] = along * out + way * sqrt(whole * whole * 0.25 - out * out)
	return way


# ---- what is laid over all of it ------------------------------------------------------

func _fade(out: PackedVector3Array) -> void:
	if not _slipping:
		return
	var left: float = 0.0
	for i: int in RigPose.ROW:
		var y: float = 1.3862944 / float(FADE.get(i, FADE_REST))
		var x: Vector3 = _slip[i]
		var j: Vector3 = _slip_speed[i] + x * y
		var e: float = exp(-y)
		_slip[i] = (x + j) * e
		_slip_speed[i] = (_slip_speed[i] - j * y) * e
		if i == RigPose.HAND_L or i == RigPose.HAND_R:
			out[i] = RigPose.turned_by(out[i], _slip[i])
		else:
			out[i] += _slip[i]
		left = maxf(left, _slip[i].length_squared())
	_slipping = left > 0.0000004


## Nobody stands like a photograph: the weight goes from foot to foot, the
## chest fills, the hands circle. Three clocks that never line up, so it does
## not repeat. A pose that is held after its clip has run out lives like a
## stance, and hands that rest on a hip or a knee stay there meanwhile.
func _breathe(out: PackedVector3Array) -> void:
	_worn_out = move_toward(_worn_out, weary, 0.012)
	_breath += TAU / lerpf(97.0, 56.0, _worn_out)
	var over: float = 0.0 if _track == null else clampf((clip_at - _track.length + 20.0) / 40.0, 0.0, 1.0)
	var much: float = (1.0 - _go) * (1.0 if _track == null else lerpf(0.45, 1.0, over))
	if much < 0.01:
		return
	var deep: float = 1.0 + 2.2 * _worn_out
	var hang: float = _worn_out * (1.0 if _track == null else 0.35)
	# Lying down only the chest moves.
	var sway: float = smoothstep(0.30, 0.45, out[RigPose.HIP].y)
	var left_was: Vector3 = _shoulder(out, -1.0) if over > 0.0 else Vector3.ZERO
	var right_was: Vector3 = _shoulder(out, 1.0) if over > 0.0 else Vector3.ZERO
	var a: float = _breath
	var b: float = _clock * TAU / 173.0
	var c: float = _clock * TAU / 229.0
	out[RigPose.HIP] += Vector3(0.018 * sin(b), -0.007 - 0.025 * hang + 0.008 * deep * sin(a), 0.010 * sin(c + 0.8)) * much * sway
	out[RigPose.HIP_ROT] += Vector3(0.0, 2.4 * sin(c), 1.2 * sin(b)) * much * sway
	out[RigPose.TRUNK] += Vector3(8.0 * hang - 1.9 * deep * sin(a - 0.7), 2.0 * sway * sin(c - 0.5), -1.1 * sway * sin(b - 0.4)) * much
	out[RigPose.LOOK] += Vector3(5.0 * hang - 0.9 * deep * sin(a - 1.2), 1.6 * sin(c + 1.9), 0.0) * much
	# And now and then a look round, to one side and to the other.
	var round_it: float = sin(maxf(0.0, clip_at - (_track.length if _track != null else 0.0)) * TAU / 430.0) if over > 0.0 else 0.0
	out[RigPose.LOOK].y += 11.0 * over * sway * (smoothstep(0.35, 0.8, round_it) - smoothstep(0.35, 0.8, -round_it))
	var left := Vector3(0.016 * sin(b + 0.6), -0.06 * hang + 0.018 * deep * sin(a - 0.9), 0.014 * cos(b + 0.6)) * much * sway
	var right := Vector3(0.008 * sin(b - 0.5), -0.06 * hang + 0.013 * deep * sin(a - 1.1), 0.010 * cos(c)) * much * sway
	if over > 0.0:
		left = left.lerp(left_was - _shoulder(out, -1.0), over)
		right = right.lerp(right_was - _shoulder(out, 1.0), over)
		out[RigPose.REACH].x += ((out[RigPose.HAND_L] + left).length() - out[RigPose.HAND_L].length()) * over
		out[RigPose.REACH].y += ((out[RigPose.HAND_R] + right).length() - out[RigPose.HAND_R].length()) * over
	out[RigPose.HAND_L] += left
	out[RigPose.HAND_R] += right


## Where a shoulder is, -1 the left one, for these hips and this trunk: the
## way RigSolver bends the back.
static func _shoulder(of: PackedVector3Array, side: float) -> Vector3:
	var hips: Basis = RigSolver.turned(of[RigPose.HIP_ROT])
	var up: Vector3 = Vector3(0.0, 0.09, 0.0) + RigSolver.turned(of[RigPose.TRUNK] * 0.35) * Vector3(0.0, 0.145, 0.0) \
		+ RigSolver.turned(of[RigPose.TRUNK]) * Vector3(0.17 * side, 0.178, 0.0)
	return of[RigPose.HIP] + RigSolver.flip(hips * up)


func _lean_over(out: PackedVector3Array, flat: Vector3, on_floor: bool) -> void:
	var want := Vector2.ZERO
	if on_floor and (legs_free or _track != null and feet.walking == false and sliding):
		var push: Vector3 = (vel - _vel_was) / Sim.DT
		push.y = 0.0
		var turned: float = deg_to_rad(_yaw)
		var ahead := Vector3(-sin(turned), 0.0, -cos(turned))
		var right := Vector3(cos(turned), 0.0, -sin(turned))
		var way: Vector3 = flat.normalized() if flat.length() > 0.5 else ahead
		var along: float = push.dot(way)
		var across: Vector3 = push - way * along
		var lean: Vector3 = way * along * (LEAN_GO if along > 0.0 else LEAN_STOP) + across * LEAN_TURN
		want = Vector2(lean.dot(ahead), lean.dot(right)).limit_length(LEAN_MOST)
	# A spring that runs a little past and comes back: weight, not a slider.
	var stiff: float = 0.075 if want.length() > _lean.length() else 0.034
	_lean_speed = (_lean_speed + (want - _lean) * stiff) * (0.70 if stiff > 0.05 else 0.76)
	_lean += _lean_speed
	if _lean.length() < 0.02:
		return
	out[RigPose.HIP_ROT] += Vector3(_lean.x * 0.65, 0.0, _lean.y * 0.65)
	out[RigPose.TRUNK] += Vector3(_lean.x * 0.40, 0.0, _lean.y * 0.40)
	out[RigPose.LOOK] += Vector3(_lean.x * 0.10, 0.0, _lean.y * 0.25)
	out[RigPose.HIP] += Vector3(sin(deg_to_rad(_lean.y)) * 0.42, -absf(_lean.x) * 0.0022 - absf(_lean.y) * 0.0012, sin(deg_to_rad(_lean.x)) * 0.42)


## What the last blow did, on its way out of the body: the chest goes with it
## and the head is left behind for a moment, then whips after.
func _give(out: PackedVector3Array) -> void:
	_jolt_speed = (_jolt_speed - _jolt * 0.105) * 0.74
	_jolt += _jolt_speed
	_shoved_speed = (_shoved_speed - _shoved * 0.09) * 0.76
	_shoved += _shoved_speed
	if _jolt.length_squared() < 0.0004 and _shoved.length_squared() < 0.0000004:
		return
	out[RigPose.TRUNK] += _jolt
	out[RigPose.HIP_ROT] += _jolt * 0.35
	out[RigPose.LOOK] += _jolt * 0.55 - _jolt_speed * 1.6
	out[RigPose.HIP] += _shoved


## Nobody hangs in the air like a picture. The arms go round for a hold that
## is not there, the legs tread, and the body rolls over slowly: the longer
## the flight, the more of it.
func _tumble(out: PackedVector3Array) -> void:
	_aloft = _aloft + 1.0 if adrift else 0.0
	var much: float = smoothstep(2.0, 16.0, _aloft)
	if much <= 0.0:
		return
	var a: float = _aloft * TAU / 48.0
	out[RigPose.HIP_ROT] += Vector3(-10.0 * sin(a), 6.0 * sin(a * 0.5), 9.0 * sin(a * 0.7)) * much
	out[RigPose.TRUNK] += Vector3(-8.0 * sin(a - 0.7), 7.0 * sin(a * 0.7 + 0.5), 5.0 * sin(a * 0.5)) * much
	out[RigPose.LOOK] += Vector3(6.0 * sin(a - 1.4), 5.0 * sin(a * 0.7), 0.0) * much
	for i: int in 2:
		var arm: float = a * 1.15 + (0.5 if i == 0 else 3.1)
		var leg: float = a * 1.3 + (0.9 if i == 0 else 4.0)
		out[RigPose.HAND_L + i] += Vector3(0.0, 0.15 * sin(arm), 0.13 * cos(arm)) * much
		out[RigPose.FOOT_L + i] += Vector3(0.0, 0.09 * sin(leg), 0.12 * cos(leg)) * much


## The eyes get there first: the head turns to what the player looks at while
## the body is still on its way somewhere else.
func _look_round(out: PackedVector3Array) -> void:
	var to: float = clampf(wrapf(gaze - _yaw, -180.0, 180.0), -68.0, 68.0) * gazing
	_look = _ease_to(_look, _look_speed, to, 4.0)
	_look_speed = _sprung
	out[RigPose.LOOK].y += _look
	out[RigPose.TRUNK].y += _look * 0.16


# ---- springs ----------------------------------------------------------------------------

## A critically damped spring over one tick. The new speed is left in
## _sprung. `half` is the ticks it takes to cover half the way.
var _sprung: float = 0.0


func _ease_to(x: float, speed: float, to: float, half: float) -> float:
	var y: float = 1.3862944 / half
	var off: float = x - to
	var j: float = speed + off * y
	var e: float = exp(-y)
	_sprung = (speed - j * y) * e
	return to + (off + j) * e
