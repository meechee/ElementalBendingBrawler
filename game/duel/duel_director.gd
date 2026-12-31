class_name DuelDirector
extends Node
## Stages the moments around a duel: a look at each fighter before the first
## round, the knockout in slow motion, and the winner. It only moves the
## camera and the speed of the clock. The simulation never knows it is there,
## and slow motion must stay off when a match is played over the network.

enum Shot { NONE, INTRO, KNOCKOUT, WINNER }

## Ticks each fighter is shown for before the first round, and the glide back.
const FACE_TICKS: int = 84
const GLIDE_TICKS: int = 54
## Long enough for two faces, the glide and a breath before "fight".
const INTRO_TICKS: int = FACE_TICKS * 2 + GLIDE_TICKS + 48
## Speed of the clock at the knockout, and how long it stays, in real seconds.
const SLOW: float = 0.2
const SLOW_SECONDS: float = 0.85
const RECOVER_SECONDS: float = 0.45
## The knockout is looked at this long before the camera goes to the winner.
const KNOCKOUT_SECONDS: float = 2.0
## The last blow is seen land from the player's own place for this long (real
## seconds). Then it is a cut to the side. A swing there is a third of a turn
## or more, and in the time there is for it nothing in the picture can be made out.
const BLOW_SECONDS: float = 0.15
## The pause a hit makes lasts about as long. It never holds the cut up longer.
const LONGEST_PAUSE: float = 0.35
## How many places for the camera are tried in one frame.
const PLACES_A_FRAME: int = 5
## Up to this many metres between the two the knockout is shown from the side.
const SIDE_ON: float = 5.0
## Further apart, from this far beyond one of them, with the other behind.
const DEEP: float = 3.0
const WINNER_ASIDE: float = -0.95
## At a knockout the higher of the two heads stays this far down the picture,
## under the strip that calls it, and the feet above the other line, as shares
## of the picture's height.
const HEADS_AT: float = 0.38
const FEET_AT: float = 0.94

var brawl: BrawlMatch
var camera: FollowCamera
var mine: Fighter
var slow_motion: bool = true
var shot: Shot = Shot.NONE
## Who the introduction is showing right now, or null.
var face: Fighter
var _elapsed: float = 0.0
var _framed_at: float = 0.0
## When whoever is going down came loose from the blow.
var _flies_at: float = INF
var _winner_turn: float = 0.5
var _subject: Fighter
var _other: Fighter
var _asked: Dictionary[StringName, bool] = {}
## Places still to look from: x, height, z, and how much worse than the best
## spot each is before anything stands in the way.
var _places: Array[Vector4] = []
var _their_spots: Array[Vector2] = []
var _best_cost: float = INF
var _best_eye := Vector3.ZERO
## Looking for a better place while the last one is still shown.
var _looking: bool = false


func attach(match_node: BrawlMatch, view: FollowCamera, player: Fighter) -> void:
	brawl = match_node
	camera = view
	mine = player
	brawl.round_started.connect(_on_round)
	brawl.world.combat_event.connect(_on_event)
	brawl.phase_changed.connect(_on_phase)
	if brawl.phase == BrawlMatch.Phase.WARMUP and brawl.round_number == 1:
		_on_round(1)


## Whatever is on, the player has the camera again and time runs normally.
func cut() -> void:
	shot = Shot.NONE
	face = null
	if camera != null and is_instance_valid(camera):
		camera.stage = 0.0
	_run_at(1.0)


## A button press ends the introduction.
func skip_intro() -> void:
	if shot == Shot.INTRO and brawl.phase == BrawlMatch.Phase.WARMUP and brawl.phase_ticks_left > 60:
		brawl.phase_ticks_left = 60
		cut()


func _exit_tree() -> void:
	_run_at(1.0)


## Speed of the simulation. It counts ticks and ignores how long each took,
## so slowing it means fewer ticks a second. Everything drawn by hand counts
## the same ticks and slows with it; the camera and the display do not.
static func _run_at(speed: float) -> void:
	Engine.physics_ticks_per_second = maxi(6, roundi(Sim.TICK_RATE * speed))


func _on_round(number: int) -> void:
	cut()
	_asked.clear()
	if number == 1 and brawl.phase_ticks_left >= FACE_TICKS * 2 + GLIDE_TICKS:
		_begin(Shot.INTRO)


func _on_phase(p: BrawlMatch.Phase) -> void:
	if p == BrawlMatch.Phase.FIGHT and shot == Shot.INTRO:
		cut()
	elif p == BrawlMatch.Phase.MATCH_END:
		_subject = brawl.fighters_on(brawl.match_winner)[0]
		_begin(Shot.WINNER)


func _on_event(e: CombatEvent) -> void:
	if e.type == CombatEvent.Type.KNOCKOUT and brawl.phase == BrawlMatch.Phase.FIGHT:
		_subject = brawl.world.fighter_in_slot(e.target)
		for f: Fighter in brawl.world.fighters:
			if f != _subject:
				_other = f
		_begin(Shot.KNOCKOUT)
	elif e.source == mine.slot and (e.type == CombatEvent.Type.GUARD_BREAK or e.type == CombatEvent.Type.HIT) and e.amount >= 12.0:
		camera.add_kick(3.0 + e.amount * 0.08)
	elif e.type == CombatEvent.Type.PERFECT_GUARD and e.target == mine.slot:
		camera.add_kick(5.0)


func _begin(next: Shot) -> void:
	shot = next
	_elapsed = 0.0
	face = _opponent() if next == Shot.INTRO else null
	if next == Shot.WINNER:
		_frame_winner()
	camera.stage_pair.clear()
	_looking = false
	if next == Shot.KNOCKOUT:
		_framed_at = INF
		_flies_at = INF
		_start_looking()


func _process(delta: float) -> void:
	if shot == Shot.NONE or camera == null or not is_instance_valid(camera):
		return
	_elapsed += delta
	match shot:
		Shot.INTRO:
			_play_intro()
		Shot.KNOCKOUT:
			_play_knockout()
		Shot.WINNER:
			_play_winner()


func _play_intro() -> void:
	var at: int = brawl.config.first_warmup_ticks - brawl.phase_ticks_left
	if at < FACE_TICKS * 2:
		# The opponent first, then the player.
		var second: bool = at >= FACE_TICKS
		var who: Fighter = mine if second else _opponent()
		face = who
		_ask(who, &"intro")
		_face_shot(who, float(at % FACE_TICKS) / FACE_TICKS, 1.0 if second else -1.0)
		camera.stage = 1.0
	else:
		var u: float = clampf(float(at - FACE_TICKS * 2) / GLIDE_TICKS, 0.0, 1.0)
		face = null
		camera.stage = 1.0 - u
		if u >= 1.0:
			cut()


## A low shot from in front, drifting sideways, close enough for the face.
func _face_shot(who: Fighter, u: float, side: float) -> void:
	var angle: float = side * lerpf(0.62, 0.34, u)
	var from: Vector2 = who.facing.rotated(angle)
	var back: float = 2.7
	if not brawl.world.collision.segment_clear(who.pos2(), who.pos2() + from * (back + 0.4), 1.2):
		from = who.facing.rotated(-angle)
	var eye: Vector2 = who.pos2() + from * back
	var foot: Vector3 = who.get_global_transform_interpolated().origin if who.is_inside_tree() else who.pos
	camera.stage_eye = Vector3(eye.x, 1.05 + 0.12 * u, eye.y)
	camera.stage_look = foot + Vector3(0, 1.18, 0)
	camera.stage_fov = 44.0


func _play_knockout() -> void:
	# The blow snaps: whoever takes it hangs still for a moment as after any
	# hit, at full speed. What is slow is the flight.
	if _flies_at == INF and (_subject.hit_pause <= 0 or _elapsed > LONGEST_PAUSE):
		_flies_at = _elapsed
	if slow_motion and _flies_at != INF:
		var back: float = clampf((_elapsed - _flies_at - SLOW_SECONDS) / RECOVER_SECONDS, 0.0, 1.0)
		_run_at(lerpf(SLOW, 1.0, back))
	if _elapsed > KNOCKOUT_SECONDS and brawl.phase == BrawlMatch.Phase.ROUND_END and _other != null \
			and not _other.is_knocked_out():
		_ask(_other, &"win")
	_look_from(PLACES_A_FRAME)
	if _elapsed < BLOW_SECONDS or _flies_at == INF:
		return
	# From the side, both of them in the picture. If stone gets in the way of
	# whoever is going down, cut to the best angle there is now.
	if _framed_at == INF:
		_look_from(_places.size())
		camera.stage_pair.assign([_subject, _other])
		_take_the_place()
		camera.cut_in()
	elif _looking:
		if _places.is_empty():
			_looking = false
			_take_the_place()
			camera.cut_in()
	elif _elapsed - _framed_at > 0.5 and not _sees(camera.stage_eye, _subject.pos2(), 0.7 if _subject.pos.y > 0.4 else 0.35):
		_looking = true
		_start_looking()
	_hold_both(0.1)


## Turn and zoom so both fighters stand inside the picture with room to
## spare, however far and however high the blow carried one of them.
func _hold_both(share: float) -> void:
	var eye := Vector2(camera.stage_eye.x, camera.stage_eye.z)
	var to_a: Vector2 = _other.pos2() - eye
	var to_b: Vector2 = _subject.pos2() - eye
	var between: float = to_a.angle_to(to_b)
	var middle: Vector2 = eye + to_a.normalized().rotated(between * 0.5) * (to_a.length() + to_b.length()) * 0.5
	var shape: Vector2 = camera.get_viewport().get_visible_rect().size if camera.is_inside_tree() else Vector2(16, 9)
	# The layout keeps to 16:9 in the middle of a wider screen; so does this.
	var aspect: float = minf(shape.x / maxf(shape.y, 1.0), 16.0 / 9.0)
	# Someone lying down reaches a good way past their feet.
	var half: float = absf(between) * 0.5 + (2.1 if _subject.is_grounded() else 1.5) / maxf(minf(to_a.length(), to_b.length()), 1.0)
	var need: float = rad_to_deg(2.0 * atan(tan(minf(half, 1.2)) / aspect))
	# The same upright: a blow can throw somebody well over the other's head.
	var top: float = -INF
	var foot: float = INF
	for of: Array in [[_other, to_a.length(), 2.1], [_subject, to_b.length(), 1.2 if _subject.is_grounded() else 1.9]]:
		var far: float = maxf(of[1], 0.5)
		var high: float = (of[0] as Fighter).pos.y
		top = maxf(top, atan((high + float(of[2]) - camera.stage_eye.y) / far))
		foot = minf(foot, atan((high - camera.stage_eye.y) / far))
	need = maxf(need, rad_to_deg((top - foot) / (FEET_AT - HEADS_AT)))
	camera.stage_fov = lerpf(camera.stage_fov, clampf(need, 34.0, 78.0), share)
	var lens: float = deg_to_rad(camera.stage_fov)
	var tilt: float = minf(top - lens * (0.5 - HEADS_AT), foot + lens * (FEET_AT - 0.5))
	var look := Vector3(middle.x, camera.stage_eye.y + tan(clampf(tilt, -1.2, 1.2)) * eye.distance_to(middle), middle.y)
	camera.stage_look = camera.stage_look.lerp(look, share)


## Pick the camera's place for the knockout: from a ring of angles and
## heights, the lowest and most side-on one with nothing in front of either
## fighter. Whoever is falling counts for more.
## Seeing past every stone from every place takes 17 ms, so it is spread over
## the frames in which the blow lands.
func _start_looking() -> void:
	var a: Vector2 = _other.pos2()
	# They are still flying: frame where they are about to land.
	var b: Vector2 = _comes_to_rest(_subject)
	var line: Vector2 = b - a if a.distance_to(b) > 0.2 else _other.facing
	# Further back for somebody on their way up.
	var rises: float = _subject.pos.y + maxf(_subject.vel.y, 0.0) ** 2 / (2.0 * Fighter.GRAVITY)
	var away: float = 3.4 + maxf(clampf(line.length(), 1.0, 9.0) * 0.62, rises * 1.1)
	var middle: Vector2 = a.lerp(b, 0.55)
	var col: CollisionWorld = brawl.world.collision
	_places.clear()
	for step: int in 16:
		var turn: float = TAU * step / 16.0
		var out: Vector2 = line.normalized().rotated(turn)
		for high: float in [1.05, 1.9, 3.0]:
			for scale: float in [1.0, 0.75]:
				var eye: Vector2 = middle + out * away * scale
				eye = col.resolve_circle(eye.limit_length(col.arena_radius - 0.6), 0.35, high)
				# Side-on is what shows the blow; end-on hides one behind the other.
				var cost: float = absf(cos(turn)) * 3.0 + (high - 1.05) * 0.9 + (1.0 - scale) * 2.0
				cost += maxf(0.0, away * 0.7 - eye.distance_to(middle)) * 2.0
				# From far enough to the side to hold a long gap, both are specks.
				cost += maxf(0.0, line.length() - SIDE_ON) * 2.0
				_places.append(Vector4(eye.x, high, eye.y, cost))
	if line.length() > SIDE_ON:
		_add_deep_places(a, b, rises)
	_places.sort_custom(func(p: Vector4, q: Vector4) -> bool: return p.w < q.w)
	_best_cost = INF
	_their_spots = [a, b]


## Places for a blow that came from far away: low down, a few steps beyond one
## of the two and a little aside, looking past that one at the other. One is
## large in front and the other small but whole behind, so the gap is depth.
## The large one is whoever goes down, unless stone hides them from close by.
func _add_deep_places(a: Vector2, b: Vector2, rises: float) -> void:
	var col: CollisionWorld = brawl.world.collision
	for past: Array in [[b, (b - a).normalized(), 0.0], [a, (a - b).normalized(), 9.0]]:
		var near: Vector2 = past[0]
		# Someone thrown high needs more room above them.
		var deep: float = DEEP + (rises * 1.2 if near == b else 0.0)
		for turn: float in [0.5, -0.5, 0.75, -0.75, 1.0, -1.0]:
			for high: float in [0.85, 1.5]:
				var eye: Vector2 = near + (past[1] as Vector2).rotated(turn) * deep
				eye = col.resolve_circle(eye.limit_length(col.arena_radius - 0.6), 0.35, high)
				var cost: float = float(past[2]) + absf(absf(turn) - 0.75) + (high - 0.85) * 0.8
				# No room there: a lens at arm's length sees a shoulder.
				cost += maxf(0.0, deep * 0.85 - eye.distance_to(near)) * 4.0
				_places.append(Vector4(eye.x, high, eye.y, cost))


## Where whoever was just knocked away will stop sliding: a wall or a stone
## in between holds them up.
func _comes_to_rest(who: Fighter) -> Vector2:
	var from: Vector2 = who.pos2()
	var to: Vector2 = from + who.knock * who.knock.length() / (2.0 * Fighter.KNOCK_DECEL)
	var share: float = 1.0
	for hit: Array in brawl.world.collision.sweep_all(from, to, 0.4):
		share = minf(share, hit[0])
	return from.lerp(to, share).limit_length(brawl.world.collision.arena_radius - 0.4)


## Look from the next `many` places. The best placed come first, and it stops at
## one whose place alone is worse than the best view so far.
func _look_from(many: int) -> void:
	var a: Vector2 = _their_spots[0]
	var b: Vector2 = _their_spots[1]
	for i: int in many:
		if _places.is_empty():
			return
		var place: Vector4 = _places.pop_front()
		if place.w >= _best_cost:
			_places.clear()
			return
		var at := Vector3(place.x, place.y, place.z)
		var cost: float = place.w
		for height: float in [0.35, 1.3]:
			if not _sees(at, b, height):
				cost += 8.0
			if not _sees(at, a, height):
				cost += 4.0
		# A stone in front of the gap between them spoils the picture too.
		for along: float in [0.3, 0.6]:
			if not _sees(at, a.lerp(b, along), 1.0):
				cost += 1.5
		if cost < _best_cost:
			_best_cost = cost
			_best_eye = at


## The camera's place for the knockout, at once.
func _frame_knockout() -> void:
	_start_looking()
	_look_from(_places.size())
	_take_the_place()


func _take_the_place() -> void:
	_framed_at = _elapsed
	camera.stage_eye = _best_eye
	_hold_both(1.0)


## Nothing standing between a point in the air and a point `height` above
## the floor at `there`. Stone lower than the line of sight does not count,
## where the line comes in over it and where it leaves.
func _sees(from: Vector3, there: Vector2, height: float) -> bool:
	var eye := Vector2(from.x, from.z)
	var tops: Dictionary[CollisionWorld.Obstacle, float] = {}
	for hit: Array in brawl.world.collision.sweep_all(eye, there, 0.08):
		tops[hit[1]] = lerpf(from.y, height, float(hit[0]))
	for hit: Array in brawl.world.collision.sweep_all(there, eye, 0.08):
		var leaves: float = lerpf(height, from.y, float(hit[0]))
		tops[hit[1]] = minf(leaves, tops.get(hit[1], leaves))
	for stone: CollisionWorld.Obstacle in tops:
		if stone.height > tops[stone]:
			return false
	return true


## Slowly round the winner, from low down.
func _play_winner() -> void:
	_ask(_subject, &"win")
	var turn: float = _winner_turn - _elapsed * 0.08 * signf(_winner_turn)
	var eye: Vector2 = _winner_eye(turn)
	# The result stands on the right of the screen, so the winner stands left.
	var out: Vector2 = (eye - _subject.pos2()).normalized()
	var right := Vector2(-out.y, out.x)
	camera.stage_eye = Vector3(eye.x, 1.0, eye.y)
	camera.stage_look = Vector3(_subject.pos.x, 1.15, _subject.pos.z) + Vector3(right.x, 0, right.y) * WINNER_ASIDE
	camera.stage_fov = 46.0
	camera.stage = 1.0


func _winner_eye(turn: float) -> Vector2:
	var eye: Vector2 = _subject.pos2() + _subject.facing.rotated(turn) * 3.3
	return brawl.world.collision.resolve_circle(eye.limit_length(brawl.world.collision.arena_radius - 0.6), 0.35, 0.8)


## The most face-on angle with nothing in front of the winner, now or by the
## time the camera has drifted a little.
func _frame_winner() -> void:
	var best_cost: float = INF
	for turn: float in [0.5, -0.5, 0.2, -0.2, 0.9, -0.9, 1.3, -1.3]:
		var cost: float = absf(absf(turn) - 0.4)
		for later: float in [0.0, 0.3]:
			var eye: Vector2 = _winner_eye(turn - later * signf(turn))
			cost += maxf(0.0, 2.6 - eye.distance_to(_subject.pos2())) * 2.0
			for height: float in [0.3, 1.2]:
				if not _sees(Vector3(eye.x, 1.0, eye.y), _subject.pos2(), height):
					cost += 4.0
		if cost < best_cost:
			best_cost = cost
			_winner_turn = turn


func _opponent() -> Fighter:
	for f: Fighter in brawl.world.fighters:
		if f != mine:
			return f
	return mine


## Ask a fighter's body to play a clip it may or may not have, once a round.
func _ask(who: Fighter, clip: StringName) -> void:
	var key := StringName("%s%d" % [clip, who.slot])
	if _asked.has(key):
		return
	_asked[key] = true
	for child: Node in who.get_children():
		if child.has_method(&"perform"):
			child.call(&"perform", clip)
