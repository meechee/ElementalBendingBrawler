extends TestCase
## The legs on their own: RigFeet, and what RigMotion makes of it, driven
## along without a fight. A foot on the floor stays where it is, a step takes
## its time, and the hips stay up over both.

const TRADES: Array[StringName] = [&"earth", &"water", &"air", &"fire"]
## Metres a foot on the floor may creep in a tick.
const STILL: float = 0.004
## Metres a foot can cover in a tick at a sprint. Before a step had a time of
## its own, starting to run straight out of a blow moved one 0.9 m.
const STEP: float = 0.45

var _ball: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _down: Array[bool] = [false, false]
var _slid: float = 0.0
var _leapt: float = 0.0


func _set_down(trade: StringName) -> RigMotion:
	var m := RigMotion.new(trade)
	m.place(Vector3.ZERO, 0.0)
	m.seen()
	_slid = 0.0
	_leapt = 0.0
	_look(m, false)
	return m


## One tick at a speed over the floor, facing a way in degrees.
func _go(m: RigMotion, speed: float, way: float, facing: float) -> void:
	m.vel = Vector3(-sin(deg_to_rad(way)), 0.0, -cos(deg_to_rad(way))) * speed
	m.at += m.vel * Sim.DT
	m.facing = facing
	m.clip_at += 1.0
	m.tick()
	_look(m, true)


func _look(m: RigMotion, count: bool) -> void:
	for i: int in 2:
		var f: RigFeet.Foot = m.feet.feet[i]
		var ball: Vector3 = f.ball()
		var far: float = Vector2(ball.x - _ball[i].x, ball.z - _ball[i].z).length()
		if count:
			_leapt = maxf(_leapt, far)
			if f.planted and _down[i] and f.at.y < 0.012:
				_slid = maxf(_slid, far)
		_ball[i] = ball
		_down[i] = f.planted


func test_a_sprint_keeps_the_hips_up() -> void:
	for trade: StringName in TRADES:
		var m: RigMotion = _set_down(trade)
		var low: float = 9.0
		var high: float = 0.0
		for i: int in 150:
			_go(m, minf(8.6, i * 0.7), 0.0, 0.0)
			if i > 40:
				low = minf(low, m.row[RigPose.HIP].y)
				high = maxf(high, m.row[RigPose.HIP].y)
		check(high - low < 0.17, "%s: the hips ride within a hand and a half of level (%.2f to %.2f)" % [trade, low, high])
		check(_slid < STILL, "%s: no foot slides at a sprint (%.3f)" % [trade, _slid])
		check(_leapt < STEP, "%s: no foot leaps at a sprint (%.2f)" % [trade, _leapt])


## Start, turn about, slow right down, sidestep, stop: nothing slides and no
## step is cut short.
func test_every_step_takes_its_time() -> void:
	for trade: StringName in TRADES:
		var m: RigMotion = _set_down(trade)
		for leg: Array in [[7.5, 0.0, 0.0, 33], [5.5, 180.0, 0.0, 21], [1.0, 180.0, 40.0, 25], [6.0, 90.0, 0.0, 28], [7.5, -45.0, -45.0, 19], [0.0, 0.0, 60.0, 30], [7.5, 60.0, 60.0, 3], [0.0, 0.0, 60.0, 30]]:
			for i: int in int(leg[3]):
				_go(m, leg[0], leg[1], leg[2])
		check(_slid < STILL, "%s: no foot slides (%.3f)" % [trade, _slid])
		check(_leapt < STEP, "%s: no foot leaps (%.2f)" % [trade, _leapt])
		for i: int in 2:
			var foot: Vector3 = m.row[RigPose.FOOT_L + i]
			check(foot.y < 0.01 and Vector2(foot.x, foot.z).length() < 0.8, "%s: both feet end on the floor under the body" % trade)


## Out of a wide stance into a sidestep with a blow on top: the foot that is
## left behind is picked up before it pulls the hips down. They used to drop
## 20 cm in one tick, and the fighter went on on its knees.
func test_a_blow_on_the_move_keeps_the_hips_up() -> void:
	for trade: StringName in TRADES:
		var light: StringName = {&"earth": &"earth_masons_three:2", &"water": &"water_running_line:2", &"air": &"air_threading_palms:2", &"fire": &"fire_bellows_combo:2"}[trade]
		for way: float in [-90.0, 90.0, 150.0, 20.0]:
			var m: RigMotion = _set_down(trade)
			m.legs_free = false
			m.play(RigLibrary.clip(trade, &"guard"))
			for i: int in 20:
				_go(m, 0.0, 0.0, 0.0)
			m.legs_free = true
			m.play(RigLibrary.clip(trade, light))
			var low: float = 9.0
			var drop: float = 0.0
			for i: int in 30:
				var was: float = m.row[RigPose.HIP].y
				_go(m, 7.0 - minf(3.5, i * 0.45), way, 0.0)
				drop = maxf(drop, was - m.row[RigPose.HIP].y)
				if i > 8:
					low = minf(low, m.row[RigPose.HIP].y)
			check(low > 0.60, "%s going %d: the hips stay up (%.2f)" % [trade, way, low])
			check(drop < 0.06, "%s going %d: and do not drop in a tick (%.2f)" % [trade, way, drop])


## A blow that throws a runner forward faster than anyone runs: a step meant
## for the run comes down far behind the body. It waits for a floor within
## reach instead of pulling the hips down to where it landed, which they did
## by 30 cm, for three ticks.
func test_a_blow_faster_than_a_run_keeps_the_hips_up() -> void:
	for trade: StringName in TRADES:
		var light: StringName = {&"earth": &"earth_masons_three:3", &"water": &"water_running_line:3", &"air": &"air_threading_palms:3", &"fire": &"fire_bellows_combo:3"}[trade]
		# Whichever foot is in the air when it goes off.
		for start: int in range(40, 60, 3):
			var m: RigMotion = _set_down(trade)
			m.legs_free = true
			for i: int in start:
				_go(m, minf(7.8, i * 0.7), 0.0, 0.0)
			m.play(RigLibrary.clip(trade, light))
			var drop: float = 0.0
			for i: int in 16:
				var was: float = m.row[RigPose.HIP].y
				_go(m, 15.0 - i * 0.7, 0.0, 0.0)
				drop = maxf(drop, was - m.row[RigPose.HIP].y)
			check(drop < 0.08, "%s, thrown forward after %d ticks of running: the hips do not drop in a tick (%.2f)" % [trade, start, drop])
			check(_slid < STILL, "%s: and no foot slides (%.3f)" % [trade, _slid])


## Driven on by a blow, or turned on the spot by the aim, the feet a clip has
## on the floor stay on it and step after the body.
func test_a_clip_does_not_skate() -> void:
	for trade: StringName in TRADES:
		var m: RigMotion = _set_down(trade)
		m.legs_free = false
		m.play(RigLibrary.clip(trade, &"guard"))
		for i: int in 24:
			_go(m, maxf(0.0, 8.0 - i * 0.55), 0.0, 0.0)
		check(_slid < 0.05, "%s: a lunge steps (%.3f)" % [trade, _slid])
		for i: int in 40:
			_go(m, 0.0, 0.0, minf(120.0, i * 15.0))
		check(_slid < 0.05, "%s: so does a turn on the spot (%.3f)" % [trade, _slid])
		check(_leapt < STEP, "%s: and none of it leaps (%.2f)" % [trade, _leapt])
		var guard: PackedVector3Array = RigLibrary.clip(trade, &"guard").keys[-1]["pose"].row()
		for i: int in 2:
			var foot: Vector3 = m.row[RigPose.FOOT_L + i]
			var meant: Vector3 = guard[RigPose.FOOT_L + i]
			check(Vector2(foot.x - meant.x, foot.z - meant.z).length() < RigFeet.HOLD + 0.06, "%s: the feet end where the guard has them" % trade)


## With `skating` they go along with the body, as on a dash.
func test_a_dash_rides_on_both_feet() -> void:
	var m: RigMotion = _set_down(&"earth")
	m.legs_free = false
	m.skating = true
	m.play(RigLibrary.clip(&"earth", &"dash"))
	var most: float = 0.0
	for i: int in 18:
		_go(m, 20.0, 0.0, 0.0)
		for k: int in 2:
			most = maxf(most, absf(m.row[RigPose.FOOT_L + k].z))
	check(most < 0.9, "both feet stay under the body at 20 m/s (%.2f)" % most)


## A dash leaves at 30 m/s and the feet come after it. They catch up without
## pulling the body down: air used to start every dodge on one knee.
func test_a_dash_does_not_start_on_one_knee() -> void:
	for trade: StringName in TRADES:
		var dash: RigClip = RigLibrary.clip(trade, &"dash")
		var lowest: float = 9.0
		for key: Dictionary in dash.keys:
			lowest = minf(lowest, (key["pose"] as RigPose).hip.y)
		for way: float in [0.0, 90.0, 180.0, -90.0, 45.0]:
			var m: RigMotion = _set_down(trade)
			for i: int in 10:
				_go(m, 0.0, 0.0, 0.0)
			m.legs_free = false
			m.skating = true
			m.play(dash)
			var low: float = 9.0
			for i: int in 10:
				_go(m, 32.0, way, 0.0)
				low = minf(low, m.row[RigPose.HIP].y)
			check(low > lowest - 0.05, "%s dashing %d: the hips stay as high as the clip has them (%.2f, lowest %.2f)" % [trade, way, low, lowest])


## A foot drawn up past the hip points the leg the way the knee should go,
## which says nothing about the knee. It must not jump to the other side.
func test_a_knee_does_not_change_sides_in_a_tick() -> void:
	var m := RigMotion.new(&"fire")
	var ahead := Vector3(0, 0, 1)
	var was := Vector3.ZERO
	for i: int in 24:
		var a: float = lerpf(-150.0, 60.0, i / 23.0)
		var leg: Vector3 = Vector3(0.04, sin(deg_to_rad(a)), cos(deg_to_rad(a))) * lerpf(0.55, 0.35, i / 23.0)
		m._bend(0, leg, RigPose.LEG, ahead)
		if i == 0:
			m.seen()
		else:
			check(was.distance_to(m._joints[0]) < 0.2, "tick %d: the knee moves %.2f m" % [i, was.distance_to(m._joints[0])])
		was = m._joints[0]
