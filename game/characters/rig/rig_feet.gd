class_name RigFeet
extends RefCounted
## Where a fighter's feet are on the floor. A foot is either planted on a spot
## or on its way to the next one, and a planted foot does not move, whatever
## the body above it does: that is what keeps a fighter from skating. The
## spots are chosen in the world, ahead of where the body is going, so the
## same few lines serve a straight run, a circle, a sidestep, a stop, a
## start and an about-turn. In a clip the same holds: the clip says where the
## feet belong, and they hold on to the floor and step there.
##
## Everything here is in world metres and degrees. RigMotion hands the result
## to the pose.

class Foot extends RefCounted:
	## -1 left, 1 right.
	var side: float = 1.0
	## The sole, and how high it is off the floor.
	var at := Vector3.ZERO
	var yaw: float = 0.0
	var heel: float = 0.0
	var planted: bool = true
	## The step it is taking.
	var from := Vector3.ZERO
	var from_yaw: float = 0.0
	var from_heel: float = 0.0
	var goal := Vector3.ZERO
	var aimed: bool = false
	## A walking foot's own time: see walk(). When it was picked up, how fast
	## its time went then, and how much faster it is to go for this step.
	var turn: float = 0.0
	var lifted: float = 0.0
	var tempo: float = 0.0
	var quick: float = 1.0
	## Ticks into a step taken from standing, and how many that takes.
	var gone: float = 0.0
	var span: float = 10.0
	## True for the one tick it comes down on.
	var landed: bool = false
	## A clip has it in the air or slides it along, and it goes where it is
	## told. `off` is what is left of the way there from where it was before.
	var led: bool = false
	var off := Vector3.ZERO
	var off_speed := Vector3.ZERO
	var off_yaw: float = 0.0
	## It has only just been taken along, where the clip had it then, and
	## where it was a tick ago.
	var taken: bool = false
	var spot := Vector3.ZERO
	var was := Vector3.ZERO
	## It was in the air or slid along as the last clip let go of it.
	var rode: bool = false
	## See note().
	var speed := Vector3.ZERO
	## The leg cannot reach the spot it holds any more.
	var strained: bool = false
	## How much of a step is behind it, 0 to 1.
	var there: float = 1.0
	## Ticks it has been kept up because the floor below it was out of reach.
	var late: int = 0

	## Before a tick moves it: how far it would go if it went on as it was. One
	## that stands on the floor goes on standing there. One that has left it
	## goes along with the body, which has come `body` metres now and had come
	## `body_was` the tick before.
	func note(body: Vector3, body_was: Vector3) -> void:
		speed = at - was
		if led or rode:
			speed = body + (speed - body_was) * 0.9
		rode = false
		was = at


	func pick_up() -> void:
		planted = false
		pick_up_from_here()


	## Should it have to step next, this is where that starts.
	func pick_up_from_here() -> void:
		aimed = false
		from = at
		from_yaw = yaw
		from_heel = heel
		gone = 0.0
		span = 8.0
		there = 0.0


	## How much the hips have to do with where it is: a leg that swings does
	## not hold them down, one that stands or is about to does.
	func bears() -> float:
		return 1.0 if planted or led else smoothstep(0.55, 1.0, there)


	## Another tick on the way from where it was to where a clip has it: it
	## starts out as fast as it was going, and is never seen to jump.
	func join(to: Vector3) -> void:
		if taken:
			taken = false
			off_speed = speed - (to - spot)
		if not led:
			led = true
			taken = true
			spot = to
			off = (at + speed - to).limit_length(OFF_MOST)
			return
		var y: float = 1.3862944 / OFF_HALF
		var j: Vector3 = off_speed + off * y
		var e: float = exp(-y)
		var next: Vector3 = (off + j) * e
		off_speed = (off_speed - j * y) * e
		off = next


	## Where it is to come down. The body can change its mind on the way, and
	## the foot goes along with that quickly but not at once: thrown into
	## reverse, it lands where it was going and brakes.
	func aim_at(spot: Vector3, much: float, swerve: float = SWERVE) -> void:
		goal = goal + ((spot - goal) * much).limit_length(swerve) if aimed else spot
		aimed = true


	func put_down() -> void:
		landed = not planted
		planted = true
		late = 0
		strained = false
		there = 1.0


	## What is left of the way down, a hand's breadth a tick.
	func settle() -> void:
		at.y = move_toward(at.y, 0.0, 0.07)


	## The part of the sole it turns on.
	func ball() -> Vector3:
		return at + Vector3(-sin(deg_to_rad(yaw)), 0.0, -cos(deg_to_rad(yaw))) * RigPose.BALL


	## Turn on the ball of the foot until the toes are within `most` degrees
	## of `to`. The heel comes up a little for it.
	func pivot(to: float, most: float) -> void:
		var by: float = wrapf(to - yaw, -180.0, 180.0)
		by = clampf(signf(by) * maxf(0.0, absf(by) - most), -PIVOT, PIVOT)
		if by == 0.0:
			return
		var was: Vector3 = ball()
		yaw += by
		at += was - ball()
		heel = maxf(heel, minf(heel + 8.0, absf(by) * 1.2))


## Standing: a foot further than this from its place, or turned further than
## this many degrees from it, takes a step.
const STRAY: float = 0.10
const TWIST: float = 26.0
## How much faster a first step is, or one that is overdue.
const QUICK: float = 1.5
## Degrees the heel comes up behind for a leg that is running out of length.
const TIPTOE: float = 46.0
## Metres in a tick the place a step is going to can shift, and the speed
## from which it can shift by as much more as the body outruns that. A blow
## throws the body forward at twice the speed of a run, and a step that
## cannot keep up comes down a metre and a half behind it.
const SWERVE: float = 0.26
## The same as it comes down, for steps taken on the spot: by then the foot is
## all but there, and would jump with it.
const LATE_SWERVE: float = 0.05
const OUTRUN: float = 7.5
## The most ticks a foot is kept up for want of a floor within reach.
const LATE: int = 6
## Share of the way back to half a stride apart the feet go in a tick.
const EVEN: float = 0.05
## Metres a foot may be from where a clip has it before it steps there: while
## the body stands, and while a blow drives it on.
const HOLD: float = 0.09
const HOLD_DRIVEN: float = 0.30
## Degrees a foot on the floor may point away from where it should, in a clip
## and on the move, and how far it can turn on its ball in a tick.
const HOLD_TWIST: float = 24.0
const WALK_TWIST: float = 52.0
const PIVOT: float = 26.0
## Ticks for half of the way to a clip's foot, and the most metres off it that
## a foot can be. From further away it is put there.
const OFF_HALF: float = 2.2
## Share of what it is turned away from there that is left after a tick.
const TURN_LEFT: float = 0.72
const OFF_MOST: float = 1.4

var stride: RigStride
var left := Foot.new()
var right := Foot.new()
var feet: Array[Foot] = []
## Where in a full stride the legs are: 0 as the right foot comes down in
## front, 0.5 as the left one does.
var phase: float = 0.0
var walking: bool = false
## How far the body has come in this tick and in the one before.
var _body := Vector3.ZERO
var _body_was := Vector3.ZERO


func _init(how: RigStride) -> void:
	stride = how
	left.side = -1.0
	feet = [left, right]


## The body above them goes on by so much in the tick that comes next.
func carry(by: Vector3) -> void:
	_body_was = _body
	_body = by


## Another tick of travelling at `vel`, with the hips facing `heading`.
## `back` is 1 when the legs are going backwards, and `fresh` says that
## nothing is swinging in time with them yet. `tops` is where the legs hang
## from and `hips` how high that is, in the measures of a pose, for a body of
## `size`: no foot is put down or kept further from there than a leg is long.
##
## Each foot keeps its own time: 0 as it lands, `duty` as it leaves the floor
## and 1 as it lands again. So a step always begins where the foot is and is
## never cut short, however suddenly the fighter starts, stops or turns, and
## the two of them drift back to half a stride apart.
func walk(body: Vector3, vel: Vector3, heading: float, back: float, fresh: bool, tops: Array[Vector3], hips: float, size: float = 1.0) -> void:
	var flat := Vector3(vel.x, 0.0, vel.z)
	var speed: float = flat.length()
	var duty: float = stride.at(stride.down, speed)
	var rate: float = clampf(speed * Sim.DT / (2.0 * stride.at(stride.step, speed)), 0.012, 0.07)
	if not walking:
		_set_off(body, flat / maxf(speed, 0.001), duty)
		if fresh:
			phase = _in_time()
	var out: Vector3 = Vector3(cos(deg_to_rad(heading)), 0.0, -sin(deg_to_rad(heading))) * stride.at(stride.width, speed)
	var push: float = stride.at(stride.push, speed) * lerpf(1.0, 0.35, back)
	var high: float = stride.at(stride.lift, speed) * lerpf(1.0, 0.6, back)
	var kick: float = stride.at(stride.kick, speed) * lerpf(1.0, 0.25, back)
	var most: float = RigPose.reach_out(hips, maxf(push, TIPTOE)) * size
	var swerve: float = SWERVE + maxf(0.0, speed - OUTRUN) * Sim.DT
	var ahead: Vector3 = (flat * Sim.DT * duty / rate * stride.reach).limit_length(RigPose.reach_out(hips, 0.0) * 0.92 * size)
	var apart: float = wrapf(left.turn - right.turn - 0.5, -0.5, 0.5) * EVEN
	for f: Foot in feet:
		f.note(_body, _body_was)
		f.landed = false
		var toes: float = heading - f.side * stride.toes_out
		var tempo: float = rate if f.planted else maxf(rate, f.tempo * 0.85) * f.quick
		f.turn = maxf(0.0, f.turn + tempo + apart * f.side)
		var top: Vector3 = tops[0] if f == left else tops[1]
		if f.planted:
			# Slowed down or turned round in the middle of a stride, a foot can
			# be left further behind than a leg is long. It goes at once then.
			# Otherwise one of them stays on the floor, unless this is a run.
			var far: bool = _flat(f.at, top + flat * Sim.DT) > most
			if far or f.turn >= duty and (duty < 0.5 or (left if f == right else right).planted):
				_lift(f, duty, rate, QUICK if far else 1.0)
			else:
				f.turn = minf(f.turn, duty)
				f.settle()
				f.heel = maxf(push * smoothstep(duty * 0.45, duty, f.turn), minf(RigPose.heel_at(hips, _flat(f.at, top) / size), TIPTOE))
				f.pivot(toes, WALK_TWIST)
				continue
		var s: float = clampf((f.turn - f.lifted) / (1.0 - f.lifted), 0.0, 1.0)
		var spot: Vector3 = Vector3(body.x, 0.0, body.z) + out * f.side + flat * Sim.DT * (1.0 - minf(f.turn, 1.0)) / tempo + ahead
		f.aim_at(spot, 0.45, swerve)
		if f.turn >= 1.0 and f.late < LATE and _flat(f.goal, top + flat * Sim.DT) > most:
			# Nowhere to put it down yet: it goes on until there is.
			f.late += 1
			f.turn = 1.0 - tempo
			s = clampf((f.turn - f.lifted) / (1.0 - f.lifted), 0.0, 1.0)
		_carry(f, s, toes, high, kick, pow(s, 0.75))
		if f.turn >= 1.0:
			f.put_down()
			f.turn = 0.0
	phase = fposmod(phase + clampf(rate + wrapf(_in_time() - phase, -0.5, 0.5) * 0.18, rate * 0.25, rate * 2.5), 1.0)


## Off the floor and on its way.
func _lift(f: Foot, from: float, rate: float, quick: float) -> void:
	f.pick_up()
	f.turn = from
	f.lifted = from
	f.tempo = rate
	f.quick = quick


## Where in a full stride the two of them are, taken together.
func _in_time() -> float:
	return fposmod(right.turn + 0.5 * wrapf(left.turn + 0.5 - right.turn, -0.5, 0.5), 1.0)


## The first step: the foot that is furthest behind goes first, and quickly.
func _set_off(body: Vector3, way: Vector3, duty: float) -> void:
	walking = true
	let_go()
	var behind: Foot = left if (left.at - body).dot(way) < (right.at - body).dot(way) else right
	# A foot already in the air is the one that goes.
	if left.planted != right.planted:
		behind = right if left.planted else left
	var other: Foot = right if behind == left else left
	other.put_down()
	other.turn = maxf(0.0, duty - 0.5)
	_lift(behind, duty, 0.0, QUICK)


## Another tick of standing over two marks on the floor. One foot at a time
## steps to its mark once it is far enough off it.
func stand(marks: Array[Vector3], yaws: PackedFloat32Array) -> void:
	_stop_walking()
	let_go()
	var up: Foot = null
	for f: Foot in feet:
		f.note(_body, _body_was)
		f.landed = false
		if not f.planted:
			up = f
	var next: Foot = null
	var most: float = 1.0
	for i: int in 2:
		var f: Foot = feet[i]
		if f.planted:
			var need: float = maxf(_flat(f.at, marks[i]) / STRAY, absf(wrapf(f.yaw - yaws[i], -180.0, 180.0)) / TWIST)
			if need > most:
				most = need
				next = f
	if next != null and (up == null or (up.gone / up.span > 0.72 and most > 2.0)):
		var far: float = _flat(next.at, marks[feet.find(next)])
		next.pick_up()
		next.span = clampf(7.0 + far * 9.0, 7.0, 13.0)
	for i: int in 2:
		var f: Foot = feet[i]
		if f.planted:
			f.settle()
			f.heel = move_toward(f.heel, 0.0, 6.0)
			continue
		f.gone += 1.0
		var s: float = clampf(f.gone / f.span, 0.0, 1.0)
		f.aim_at(marks[i], 0.6, lerpf(SWERVE, LATE_SWERVE, s))
		_carry(f, s, yaws[i], clampf(0.03 + _flat(f.from, f.goal) * 0.16, 0.04, 0.15), 16.0, s)
		if s >= 1.0:
			f.put_down()


## Whatever is in the air comes down where it is wanted, soon.
func _stop_walking() -> void:
	if not walking:
		return
	walking = false
	for f: Foot in feet:
		if not f.planted:
			f.pick_up()
			f.span = 6.0


## Put them there at once.
func put(spots: Array[Vector3], yaws: PackedFloat32Array, heels: PackedFloat32Array) -> void:
	walking = false
	for i: int in 2:
		var f: Foot = feet[i]
		f.at = spots[i]
		f.yaw = yaws[i]
		f.heel = heels[i]
		f.planted = f.at.y < 0.025
		f.landed = false
		f.led = false
		f.rode = false
		f.was = f.at
		f.speed = Vector3.ZERO
		f.strained = false
		f.pick_up_from_here()


## Another clip, or none: what comes next starts from where they are.
func let_go() -> void:
	for f: Foot in feet:
		f.rode = f.rode or f.led
		f.led = false
		f.taken = false


## Another tick of a clip that has the feet at `spots`. A foot it has in the
## air goes there. One it has on the floor holds on to the spot where it came
## down, though the body turns or is driven on over it, and once that is too
## far from where it belongs it steps there: one foot at a time, or both if
## they must. With `skates` they slide wherever the body goes.
func follow(spots: Array[Vector3], yaws: PackedFloat32Array, heels: PackedFloat32Array, vel: Vector3, skates: bool) -> void:
	_stop_walking()
	var flat := Vector3(vel.x, 0.0, vel.z)
	var allowed: float = lerpf(HOLD, HOLD_DRIVEN, smoothstep(0.8, 3.0, flat.length()))
	var need := PackedFloat32Array([0.0, 0.0])
	for i: int in 2:
		var f: Foot = feet[i]
		f.note(_body, _body_was)
		f.landed = false
		var down: bool = spots[i].y < 0.025
		if f.led or skates or not down:
			if not f.led:
				f.off_yaw = wrapf(f.yaw - yaws[i], -180.0, 180.0)
			f.join(spots[i])
			f.off_yaw *= TURN_LEFT
			f.at = spots[i] + f.off
			f.at.y = maxf(0.0, f.at.y)
			f.yaw = yaws[i] + f.off_yaw
			f.heel = move_toward(f.heel, heels[i], 26.0)
			f.landed = down and not f.planted
			f.planted = down
			f.led = skates or not down
			f.pick_up_from_here()
		elif f.planted:
			f.settle()
			f.heel = move_toward(f.heel, heels[i], 12.0)
			f.pivot(yaws[i], HOLD_TWIST)
			need[i] = _flat(f.at, spots[i]) / allowed + (3.0 if f.strained else 0.0)
	for i: int in [0, 1] if need[0] >= need[1] else [1, 0]:
		var f: Foot = feet[i]
		if f.planted and need[i] > (1.0 if feet[1 - i].planted else 2.4):
			f.pick_up()
			f.span = clampf(5.0 + _flat(f.at, spots[i]) * 5.0, 5.0, 9.0)
	for i: int in 2:
		var f: Foot = feet[i]
		if f.planted or f.led:
			continue
		f.gone += 1.0
		var s: float = clampf(f.gone / f.span, 0.0, 1.0)
		# Down where the clip will have it by then.
		var spot: Vector3 = Vector3(spots[i].x, 0.0, spots[i].z) + flat * Sim.DT * maxf(f.span - f.gone, 0.0)
		f.aim_at(spot, maxf(0.5, s), lerpf(SWERVE, LATE_SWERVE, s) + maxf(0.0, flat.length() - OUTRUN) * Sim.DT)
		_carry(f, s, yaws[i], clampf(0.03 + _flat(f.from, f.goal) * 0.15, 0.04, 0.13), 18.0, s)
		if s >= 1.0:
			f.put_down()


## Slide along with the body, as on a skid or a wet floor.
func drag(by: Vector3) -> void:
	for f: Foot in feet:
		f.at += by
		f.from += by


static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## Move a foot that is in the air to `s` of the way through its step. `rise`
## shapes when it is highest.
static func _carry(f: Foot, s: float, yaw: float, high: float, kick: float, rise: float) -> void:
	f.there = s
	var e: float = s * s * (3.0 - 2.0 * s)
	var fade: float = (1.0 - s) * (1.0 - s)
	f.at = f.from.lerp(f.goal, e)
	f.at.y = f.from.y * fade + high * sin(rise * PI)
	# It has turned the right way well before it is down.
	f.yaw = f.from_yaw + wrapf(yaw - f.from_yaw, -180.0, 180.0) * smoothstep(0.0, 0.7, s)
	# The heel comes up behind, the toes come up in front, and the whole sole
	# comes down flat.
	var up: float = 0.0
	if s < 0.30:
		up = lerpf(f.from_heel, kick, smoothstep(0.0, 0.30, s))
	elif s < 0.80:
		up = lerpf(kick, -minf(14.0, kick * 0.5), smoothstep(0.30, 0.80, s))
	else:
		up = lerpf(-minf(14.0, kick * 0.5), 0.0, smoothstep(0.80, 1.0, s))
	f.heel = up
