class_name RigTrack
extends RefCounted
## A clip laid out on the clock for one use of it: one unbroken movement
## through the clip's key poses, starting from wherever the body is and
## however fast it is already going.
##
## Three things make it move like a body and not like a slide show:
##
## 1. Every number follows a curve that passes through each key pose on its
##    own tick. It never overshoots a key by accident (the tangents are
##    Fritsch and Carlson's, "Monotone Piecewise Cubic Interpolation", 1980).
##    A blow gains speed until the tick it lands on.
## 2. The parts do not move together. The hips lead, the chest follows, the
##    hands come last: LEADS says by how many ticks. The hands are the ones
##    that arrive exactly on time.
## 3. A blow does not freeze where it lands. The body runs on a little past
##    it and comes back.

## Ticks each part runs ahead of the hands, and how much of a blow's speed it
## carries past the blow: [ticks ahead, share kept, the numbers it covers].
const LEADS: Array[Array] = [
	[1.0, 0.10, [RigPose.HIP, RigPose.TRAVEL]],
	[2.5, 0.22, [RigPose.HIP_ROT]],
	[1.3, 0.22, [RigPose.TRUNK]],
	[1.5, 0.0, [RigPose.LOOK]],
	[0.5, 0.0, [RigPose.ELBOW_L, RigPose.ELBOW_R]],
	[0.0, 0.15, [RigPose.HAND_L, RigPose.HAND_R, RigPose.REACH]],
	[0.0, 0.0, [RigPose.AIM_L, RigPose.AIM_R, RigPose.FACE_L, RigPose.FACE_R, RigPose.TURN,
		RigPose.FOOT_L, RigPose.FOOT_R, RigPose.STEP_L, RigPose.STEP_R, RigPose.KNEE_L, RigPose.KNEE_R]],
]
## Share of the time a body would need flat out that it takes to a first pose
## it is thrown into.
const HURRIED: float = 0.55
## Ticks after a blow at which the body has run furthest past it.
const RUN_ON: float = 2.0
## How hard a blow is still speeding up as it lands. 1 is an even speed.
const DRIVE: float = 2.2
## A foot that has further than this to go between two planted keys steps
## there. Nearer than that it is only dragged.
const STEP_OVER: float = 0.07

## The furthest each part can sensibly go in a tick: metres for the hips, the
## hands and the feet, degrees for the turns. Only used to share out the time
## before a blow.
const FASTEST: Dictionary[int, float] = {
	RigPose.HIP: 0.050, RigPose.HIP_ROT: 9.0, RigPose.TRUNK: 9.0,
	RigPose.HAND_L: 0.15, RigPose.HAND_R: 0.15, RigPose.FOOT_L: 0.13, RigPose.FOOT_R: 0.13,
}

var clip: RigClip
## Ticks from the start to the last key.
var length: float = 0.0
var loop: float = 0.0

var _when := PackedFloat32Array()
var _rows: Array[PackedVector3Array] = []
var _in: Array[PackedVector3Array] = []
var _out: Array[PackedVector3Array] = []
## The authored pose of each key, for the hands' drawings and the face.
var _words: Array[RigPose] = []
var _hits := PackedInt32Array()
var _hard := PackedByteArray()
var _stitched: bool = false


## `scale` stretches a clip written in ticks. `from` is the row the body is on
## and `speed` how that row is changing each tick; leave them out to start on
## the first key.
static func lay(source: RigClip, timing: Vector3i = Vector3i(10, 3, 12), scale: float = 1.0,
		from := PackedVector3Array(), speed := PackedVector3Array(), wearing: RigPose = null) -> RigTrack:
	var t := RigTrack.new()
	t.clip = source
	t.loop = source.length if source.loop else 0.0
	for k: Dictionary in source.keys:
		var pose: RigPose = k["pose"]
		t._when.append(RigClip.tick_of(k["at"], timing) if source.beats else float(k["at"]) * scale)
		# Written a little too high for its feet, a pose is let down here, on
		# its key, and not by surprise as the foot lands.
		var whole: PackedVector3Array = pose.row().duplicate()
		whole[RigPose.HIP].y -= RigPose.sinks(whole)
		t._rows.append(whole)
		t._words.append(pose)
		t._hard.append(1 if k["ease"] == RigClip.Ease.HIT else 0)
	if t._rows.is_empty():
		t._when.append(0.0)
		t._rows.append(RigPose.new().row())
		t._words.append(RigPose.new())
		t._hard.append(0)
	if not from.is_empty():
		t._stitch(source, from, wearing)
	t._shape(source, speed)
	t.length = t._when[-1]
	return t


## Begin from the body's own pose, and share the time before the first blow
## out over the way there: a gather that has far to come gets longer, and one
## the body is nearly in already gets none. Where there is not the time to go
## through every gathering pose, the corners are cut, which is what makes the
## second and third blow of a string grow out of the one before.
func _stitch(source: RigClip, from: PackedVector3Array, wearing: RigPose) -> void:
	_stitched = true
	var blow: int = _hard.find(1)
	if blow < 0:
		blow = mini(1, _when.size() - 1)
	_when.insert(0, 0.0)
	_rows.insert(0, from)
	_words.insert(0, wearing if wearing != null else _words[0])
	_hard.insert(0, 0)
	blow += 1
	if blow < 2:
		_when[1] = maxf(_when[1], source.soon)
		if _when.size() > 2:
			# Further away it takes a little longer, if there is the time.
			_when[1] = clampf(_ticks_between(_rows[0], _rows[1]) * HURRIED, _when[1], maxf(_when[1], lerpf(_when[1], _when[2], 0.6)))
		return
	var need := PackedFloat32Array()
	var whole: float = 0.0
	for k: int in range(1, blow + 1):
		need.append(_ticks_between(_rows[k - 1], _rows[k]) + 0.5)
		whole += need[-1]
	var room: float = _when[blow]
	var gone: float = 0.0
	for k: int in range(1, blow):
		gone += need[k - 1]
		var fair: float = room * gone / whole
		_when[k] = lerpf(_when[k], fair, 0.7 if k > 1 else 0.9)
		_when[k] = clampf(_when[k], _when[k - 1] + 1.5, room - (blow - k) * 1.5)
	var cut: float = clampf(1.0 - room / whole, 0.0, 0.8)
	if cut > 0.02:
		var straight: Array[PackedVector3Array] = []
		for k: int in range(1, blow):
			var u: float = (_when[k] - _when[k - 1]) / maxf(_when[k + 1] - _when[k - 1], 0.001)
			var mid := PackedVector3Array()
			mid.resize(RigPose.ROW)
			for i: int in RigPose.ROW:
				mid[i] = _rows[k][i].lerp(_rows[k - 1][i].lerp(_rows[k + 1][i], u), cut)
			# A foot that is meant to be down stays down.
			for f: int in [RigPose.FOOT_L, RigPose.FOOT_R]:
				if _rows[k][f].y < 0.015:
					mid[f].y = 0.0
			straight.append(mid)
		for k: int in range(1, blow):
			_rows[k] = straight[k - 1]


## Ticks the body would need from one row to the next, going flat out.
static func _ticks_between(a: PackedVector3Array, b: PackedVector3Array) -> float:
	var most: float = 0.0
	for i: int in FASTEST:
		most = maxf(most, (a[i] - b[i]).length() / float(FASTEST[i]))
	return most


func _shape(source: RigClip, speed: PackedVector3Array) -> void:
	var n: int = _rows.size()
	var skip: int = 1 if _stitched else 0
	for k: int in n:
		var arrive := PackedVector3Array()
		var leave := PackedVector3Array()
		arrive.resize(RigPose.ROW)
		leave.resize(RigPose.ROW)
		_in.append(arrive)
		_out.append(leave)
	for k: int in n:
		var before: int = k - 1
		var after: int = k + 1
		var h0: float = 0.0
		var h1: float = 0.0
		if loop > 0.0:
			before = posmod(k - 1, n)
			after = (k + 1) % n
			h0 = _when[k] - _when[before] + (loop if before >= k else 0.0)
			h1 = _when[after] - _when[k] + (loop if after <= k else 0.0)
		else:
			h0 = _when[k] - _when[before] if before >= 0 else 0.0
			h1 = _when[after] - _when[k] if after < n else 0.0
		var ease: RigClip.Ease = RigClip.Ease.FLOW
		if k >= skip and k - skip < source.keys.size():
			ease = source.keys[k - skip]["ease"]
		var snaps_next: bool = k + 1 - skip < source.keys.size() and k + 1 - skip >= 0 and source.keys[k + 1 - skip]["ease"] == RigClip.Ease.SNAP
		if ease == RigClip.Ease.HIT:
			_hits.append(k)
		for i: int in RigPose.ROW:
			var here: Vector3 = _rows[k][i]
			var d0: Vector3 = (here - _rows[before][i]) / h0 if h0 > 0.0001 else Vector3.ZERO
			var d1: Vector3 = (_rows[after][i] - here) / h1 if h1 > 0.0001 else Vector3.ZERO
			if h0 <= 0.0001:
				# The first key: carry on at the speed the body already has.
				_out[k][i] = speed[i] if not speed.is_empty() else Vector3.ZERO
			elif h1 <= 0.0001:
				# The last key. Unless it is written to come to rest there, the
				# body is still moving as the clip lets go of it.
				if ease == RigClip.Ease.HIT:
					_in[k][i] = d0 * DRIVE
				elif ease == RigClip.Ease.FLOW:
					_in[k][i] = d0 * 0.7
			elif ease == RigClip.Ease.HIT:
				_in[k][i] = d0 * DRIVE
			elif ease == RigClip.Ease.SLOW or ease == RigClip.Ease.SNAP:
				pass
			else:
				var m: Vector3 = _through(d0, d1, h0, h1)
				_in[k][i] = m
				_out[k][i] = m
			if snaps_next and h1 > 0.0001:
				_out[k][i] = d1 * 2.8
		for f: int in [RigPose.FOOT_L, RigPose.FOOT_R]:
			_ground(k, f, before if h0 > 0.0001 else -1, h0)


## Feet come down hard and straight, and leave the floor from rest.
func _ground(k: int, f: int, before: int, h0: float) -> void:
	if _rows[k][f].y > 0.015:
		return
	_in[k][f] = Vector3.ZERO
	_out[k][f] = Vector3.ZERO
	if before >= 0 and _rows[before][f].y > 0.04:
		_in[k][f] = Vector3(0.0, (_rows[k][f].y - _rows[before][f].y) / h0 * DRIVE, 0.0)


static func _through(d0: Vector3, d1: Vector3, h0: float, h1: float) -> Vector3:
	return Vector3(_through1(d0.x, d1.x, h0, h1), _through1(d0.y, d1.y, h0, h1), _through1(d0.z, d1.z, h0, h1))


## The speed to pass a key at: none where the number turns back, otherwise
## the mean of the speeds either side that cannot overshoot.
static func _through1(d0: float, d1: float, h0: float, h1: float) -> float:
	if d0 * d1 <= 0.0:
		return 0.0
	var w0: float = 2.0 * h1 + h0
	var w1: float = h1 + 2.0 * h0
	return (w0 + w1) / (w0 / d0 + w1 / d1)


## The row for a moment, in ticks since the start.
func row(at: float) -> PackedVector3Array:
	var out := PackedVector3Array()
	out.resize(RigPose.ROW)
	# At the very start nothing may lead yet, or the hips would jump.
	var ahead: float = smoothstep(0.0, 3.0, at) if _stitched else 1.0
	for part: Array in LEADS:
		var t: float = at + float(part[0]) * ahead
		if loop > 0.0:
			t = fposmod(t, loop)
		var b: int = 0
		while b < _when.size() and _when[b] <= t:
			b += 1
		var a: int = b - 1
		var a_at: float = _when[a] if a >= 0 else _when[0]
		var b_at: float = _when[b] if b < _when.size() else 0.0
		if loop > 0.0:
			if a < 0:
				a = _when.size() - 1
				a_at = _when[a] - loop
			if b >= _when.size():
				b = 0
				b_at = _when[0] + loop
		elif a < 0:
			a = 0
			b = 0
		elif b >= _when.size():
			b = a
		if a == b:
			for i: int in part[2]:
				out[i] = _rows[a][i]
		else:
			var h: float = maxf(b_at - a_at, 0.0001)
			var u: float = (t - a_at) / h
			var u2: float = u * u
			var u3: float = u2 * u
			var c0: float = 2.0 * u3 - 3.0 * u2 + 1.0
			var c1: float = (u3 - 2.0 * u2 + u) * h
			var c2: float = 3.0 * u2 - 2.0 * u3
			var c3: float = (u3 - u2) * h
			var ra: PackedVector3Array = _rows[a]
			var rb: PackedVector3Array = _rows[b]
			var va: PackedVector3Array = _out[a]
			var vb: PackedVector3Array = _in[b]
			for i: int in part[2]:
				out[i] = ra[i] * c0 + va[i] * c1 + rb[i] * c2 + vb[i] * c3
			if float(part[1]) == 0.0 and part[2].has(RigPose.FOOT_L):
				_step(out, RigPose.FOOT_L, ra, rb, u)
				_step(out, RigPose.FOOT_R, ra, rb, u)
		if float(part[1]) > 0.0:
			_run_on(out, part, t)
	return out


## A foot with somewhere to go between two keys picks itself up and is down
## again a little before the key, so the blow lands on a planted leg.
static func _step(out: PackedVector3Array, f: int, ra: PackedVector3Array, rb: PackedVector3Array, u: float) -> void:
	var a: Vector3 = ra[f]
	var b: Vector3 = rb[f]
	if a.y > 0.045 or b.y > 0.045:
		return
	var far: float = Vector2(b.x - a.x, b.z - a.z).length()
	if far < STEP_OVER:
		return
	var s: float = clampf((u - 0.08) / 0.74, 0.0, 1.0)
	var e: float = s * s * (3.0 - 2.0 * s)
	out[f] = Vector3(lerpf(a.x, b.x, e), lerpf(a.y, b.y, e) + sin(s * PI) * minf(0.11, far * 0.30), lerpf(a.z, b.z, e))


## What the body still carries past the blows it has landed.
func _run_on(out: PackedVector3Array, part: Array, t: float) -> void:
	for k: int in _hits:
		var since: float = (t - _when[k]) / RUN_ON
		if since <= 0.0 or since > 9.0:
			continue
		var past: float = float(part[1]) * since * exp(1.0 - since)
		for i: int in part[2]:
			out[i] += _in[k][i] * past


## The key whose drawings (hands, face) belong to a moment. They are swapped
## while the hand is on its way, late for a blow.
func _word(at: float, late: float) -> RigPose:
	if loop > 0.0:
		at = fposmod(at, loop)
	var b: int = 0
	while b < _when.size() and _when[b] <= at:
		b += 1
	if b == 0:
		return _words[0]
	if b >= _when.size():
		return _words[-1]
	var u: float = (at - _when[b - 1]) / maxf(_when[b] - _when[b - 1], 0.0001)
	return _words[b] if u >= (late if _hard[b] == 1 else 0.45) else _words[b - 1]


func grips(at: float) -> RigPose:
	return _word(at, 0.5)


func face(at: float) -> RigPose:
	return _word(at, 0.7)


## The whole pose for a moment, for tools and tests.
func pose(at: float) -> RigPose:
	var p := RigPose.new()
	p.read(row(at))
	var worn: RigPose = grips(at)
	p.grip_l = worn.grip_l
	p.grip_r = worn.grip_r
	p.expression = face(at).expression
	return p
