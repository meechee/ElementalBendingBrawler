class_name RigFeet
extends RefCounted
## Where a fighter's feet are on the floor. A foot is either planted on a spot
## or on its way to the next one, and a planted foot does not move, whatever
## the body above it does: that is what keeps a fighter from skating. The
## spots are chosen in the world, ahead of where the body is going, so the
## same few lines serve a straight run, a circle, a sidestep, a stop, a
## start and an about-turn.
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
	var gone: float = 0.0
	var span: float = 10.0
	## True for the one tick it comes down on.
	var landed: bool = false

	func pick_up() -> void:
		planted = false
		aimed = false
		from = at
		from_yaw = yaw
		from_heel = heel
		gone = 0.0

	func put_down() -> void:
		landed = not planted
		planted = true
		at.y = 0.0


## Standing: a foot further than this from its place, or turned further than
## this many degrees from it, takes a step.
const STRAY: float = 0.10
const TWIST: float = 26.0

var stride: RigStride
var left := Foot.new()
var right := Foot.new()
var feet: Array[Foot] = []
## Where in a full stride the legs are: 0 as the right foot comes down in
## front, 0.5 as the left one does.
var phase: float = 0.0
var walking: bool = false


func _init(how: RigStride) -> void:
	stride = how
	left.side = -1.0
	feet = [left, right]


## Another tick of travelling at `vel`, with the hips facing `heading`.
## `back` is 1 when the legs are going backwards.
func walk(body: Vector3, vel: Vector3, heading: float, back: float) -> void:
	var flat := Vector3(vel.x, 0.0, vel.z)
	var speed: float = flat.length()
	var duty: float = stride.at(stride.down, speed)
	if not walking:
		_set_off(body, flat / maxf(speed, 0.001), duty)
	var rate: float = clampf(speed * Sim.DT / (2.0 * stride.at(stride.step, speed)), 0.012, 0.07)
	phase = fposmod(phase + rate, 1.0)
	var out: Vector3 = Vector3(cos(deg_to_rad(heading)), 0.0, -sin(deg_to_rad(heading))) * stride.at(stride.width, speed)
	var push: float = stride.at(stride.push, speed) * lerpf(1.0, 0.35, back)
	for f: Foot in feet:
		f.landed = false
		var c: float = turn_of(f)
		if f.planted and c >= duty and c < 0.97:
			f.pick_up()
		elif not f.planted and c < duty:
			f.put_down()
		if f.planted:
			f.at.y = 0.0
			f.heel = push * smoothstep(duty * 0.45, duty, c)
			continue
		var s: float = clampf((c - duty) / (1.0 - duty), 0.0, 1.0)
		var ticks_left: float = (1.0 - c) / rate
		var spot: Vector3 = Vector3(body.x, 0.0, body.z) + out * f.side + flat * Sim.DT * (ticks_left + duty / rate * stride.reach)
		# The body can change its mind on the way; the foot follows quickly
		# but not at once.
		f.goal = f.goal.lerp(spot, 0.45) if f.aimed else spot
		f.aimed = true
		_carry(f, s, heading - f.side * stride.toes_out, stride.at(stride.lift, speed) * lerpf(1.0, 0.6, back),
			stride.at(stride.kick, speed) * lerpf(1.0, 0.25, back), pow(s, 0.75))


## Where one foot is in its own stride: 0 as it lands.
func turn_of(f: Foot) -> float:
	return fposmod(phase + (0.0 if f == right else 0.5), 1.0)


## The first step: the foot that is furthest behind goes first.
func _set_off(body: Vector3, way: Vector3, duty: float) -> void:
	walking = true
	var behind: Foot = left if (left.at - body).dot(way) < (right.at - body).dot(way) else right
	# A foot already in the air is the one that goes.
	if left.planted != right.planted:
		behind = right if left.planted else left
	phase = fposmod(duty - (0.0 if behind == right else 0.5), 1.0)
	var other: Foot = right if behind == left else left
	other.put_down()
	behind.pick_up()


## Another tick of standing over two marks on the floor. One foot at a time
## steps to its mark once it is far enough off it.
func stand(marks: Array[Vector3], yaws: PackedFloat32Array) -> void:
	if walking:
		# Whatever is in the air comes down where it is wanted, soon.
		walking = false
		for f: Foot in feet:
			if not f.planted:
				f.pick_up()
				f.span = 6.0
	var up: Foot = null
	for f: Foot in feet:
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
			f.at.y = 0.0
			f.heel = move_toward(f.heel, 0.0, 6.0)
			continue
		f.gone += 1.0
		var s: float = clampf(f.gone / f.span, 0.0, 1.0)
		f.goal = f.goal.lerp(marks[i], 0.6) if f.aimed else marks[i]
		f.aimed = true
		_carry(f, s, yaws[i], clampf(0.03 + _flat(f.from, f.goal) * 0.16, 0.04, 0.15), 16.0, s)
		if s >= 1.0:
			f.put_down()


## The feet belong to a clip for now: only remember where it has them.
func follow(spots: Array[Vector3], yaws: PackedFloat32Array, heels: PackedFloat32Array) -> void:
	walking = false
	for i: int in 2:
		var f: Foot = feet[i]
		f.at = spots[i]
		f.yaw = yaws[i]
		f.heel = heels[i]
		f.landed = false
		var on_floor: bool = f.at.y < 0.025
		if not on_floor and f.planted:
			f.pick_up()
			f.span = 8.0
		elif not on_floor:
			f.from = f.at
			f.from_yaw = f.yaw
			f.from_heel = f.heel
			f.gone = 0.0
		f.planted = on_floor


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
	var e: float = s * s * (3.0 - 2.0 * s)
	var fade: float = (1.0 - s) * (1.0 - s)
	f.at = f.from.lerp(f.goal, e)
	f.at.y = f.from.y * fade + high * sin(rise * PI)
	f.yaw = f.from_yaw + wrapf(yaw - f.from_yaw, -180.0, 180.0) * e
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
