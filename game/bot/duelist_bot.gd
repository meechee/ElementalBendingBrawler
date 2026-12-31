class_name DuelistBot
extends SparringBot
## The opponent for a duel. It presses the same buttons a player does and it
## sees the other fighter late: everything it knows about them is as old as
## its reaction time. It fights in moods (press, spar, stonework) that change
## every few seconds, so a round has a rhythm and not one repeated answer.
##
## Three levels differ in reaction time, aim, how often they choose badly,
## how often they meet a blow with a perfect guard, and use of cover.

enum Level { EASY, NORMAL, HARD }
enum Mood { PRESS, SPAR, STONEWORK }
enum Act { MOVE, LIGHT, HEAVY, RAISE, SEND, SIGNATURE, DASH, GUARD }

const LEVEL_NAMES: Array[String] = ["Easy", "Normal", "Hard"]
## Ticks before it notices anything: 500, 300 and 180 ms.
const REACTION: Array[int] = [30, 18, 11]
const THINK: Array[int] = [15, 10, 7]
const AIM_ERROR: Array[float] = [9.0, 4.5, 1.5]
## The most it can turn its aim in a tick, in degrees.
const TURN: Array[float] = [7.0, 11.0, 16.0]
## How often it picks something other than its best idea.
const MISTAKES: Array[float] = [0.35, 0.14, 0.04]
## How often it does something about an attack it has noticed, and how often
## that is a perfect guard when it could be one.
const DEFENDS: Array[float] = [0.35, 0.65, 0.88]
const PERFECT: Array[float] = [0.05, 0.25, 0.55]
const USES_COVER: Array[float] = [0.1, 0.4, 0.75]
## How often it follows a blow that landed with the best thing that can come
## after it, and how often it rolls up when it has been thrown.
const FOLLOWS: Array[float] = [0.25, 0.6, 0.85]
const ROLLS_UP: Array[float] = [0.1, 0.35, 0.65]
## Breathing space after an attack, in ticks, shortest and longest. Without
## it two bots trade blows without a pause and nobody watching can follow.
const REST_LEAST: Array[int] = [90, 60, 42]
const REST_MOST: Array[int] = [200, 150, 115]
## With no blow landed either way for this long it goes on the attack.
const PATIENCE: int = 330
## How long someone is taken to be open after running into a perfect guard.
const LEFT_OPEN: int = 24
## Arm's length: where a string of lights is thrown from.
const CLOSE: float = 2.9
## The same for a trade whose lights reach further than an arm.
const LASH: float = 4.4
## Nearer than this it keeps its front to the other fighter.
const SQUARES_WITHIN: float = 4.2


## What the other fighter looked like on one tick.
class Glimpse extends RefCounted:
	var tick: int
	var pos: Vector2
	var vel: Vector2
	var facing: Vector2
	var status: Fighter.Status
	var move_slot: StringName
	var t: int
	var startup: int
	var total: int
	var guarding: bool
	var stun: int
	var fallen: bool
	var safe: int

	static func of(f: Fighter, now: int) -> Glimpse:
		var g := Glimpse.new()
		g.tick = now
		g.pos = f.pos2()
		g.vel = Vector2(f.vel.x, f.vel.z)
		g.facing = f.facing
		g.status = f.status
		g.guarding = f.guarding
		g.stun = f.stun_ticks
		g.fallen = f.fallen
		g.safe = f.invulnerable_ticks
		if f.current != null:
			g.move_slot = f.current_slot
			g.t = f.current.t
			g.startup = f.current.data.startup
			g.total = f.current.total_ticks()
		return g


var level: Level = Level.NORMAL
var _reaction: int = 18
var _seen: Array[Glimpse] = []
var _watching: int = -1
var _mood: Mood = Mood.SPAR
var _mood_until: int = 0
var _aim: Vector2 = Vector2.ZERO
var _aim_off: float = 0.0
var _guard_from: int = -1
var _guard_until: int = -1
var _last_blow: int = 0
var _last_health: float = 0.0
var _their_health: float = 0.0
## Lights left of the string it has begun.
var _string_left: int = 0
var _last_string: int = -1000
## Since when a loose rock has stood ready to send.
var _rock_since: int = 0
var _rest_until: int = 0
var _rock_warned: int = -1000
var _hide_at: Vector2 = Vector2.INF
var _hide_until: int = 0
## Attacks already dealt with, so each is answered once: id -> tick noticed.
var _answered: Dictionary[int, int] = {}
var _first_seen: Dictionary[int, int] = {}
var _stuck_from: Vector2 = Vector2.INF
var _stuck_since: int = 0
## A dodge it has decided on: when to press, and which way.
var _dodge_at: int = -1
var _dodge_way: Vector2 = Vector2.ZERO
## The move already followed up, and the fall already decided about, so that
## it makes up its mind once: the ticks they began.
var _followed: int = -1
var _fell: int = -1
## The perfect guard already made use of, and until when it leaves them open.
var _met: int = -1000
var _open_until: int = -1


func _init(seed_value: int = 1, difficulty: Level = Level.NORMAL) -> void:
	super(seed_value)
	level = difficulty
	_reaction = REACTION[level]


func reset() -> void:
	# Not back to the first seed: a bot that opened every round the same way
	# would be learnt in two.
	var keep: int = rng.state
	super()
	rng.state = keep
	_seen.clear()
	_watching = -1
	_mood_until = 0
	_aim = Vector2.ZERO
	_guard_from = -1
	_guard_until = -1
	_last_blow = -1
	_last_health = 0.0
	_their_health = 0.0
	_string_left = 0
	_last_string = -1000
	_rock_since = 0
	_rest_until = 0
	_rock_warned = -1000
	_hide_until = 0
	_answered.clear()
	_first_seen.clear()
	_stuck_from = Vector2.INF
	_dodge_at = -1
	_followed = -1
	_fell = -1
	_met = -1000
	_open_until = -1


func sample(f: Fighter, w: SimWorld) -> InputRecord:
	var target: Fighter = w.nearest_enemy(f, true)
	if target == null:
		_seen.clear()
		_watching = -1
		return super(f, w)
	if target.slot != _watching:
		_watching = target.slot
		_seen.clear()
	_seen.append(Glimpse.of(target, w.tick))
	while _seen.size() > _reaction + 1:
		_seen.pop_front()
	_last_seen = target.pos2()
	_note_blows(f, target, w)
	var g: Glimpse = _seen[0]
	var lag: int = w.tick - g.tick
	var at: Vector2 = _where_now(g, lag)
	_turn_to(f, at)
	_make_it_count(f, w, at)
	_watch_for_attacks(f, target, w, g, lag, at)
	if f.status == Fighter.Status.MOVE and f.current_slot == Sim.SLOT_MOBILITY and not f.clean:
		_kick_out_of_it(f, w, at)
	elif f.status == Fighter.Status.MOVE and (f.landed or (f.links.flows_from_a_miss() and f.current.t >= f.current.settles_at())):
		_follow_up(f, w, at)
	elif f.fallen:
		_mind_the_landing(f, w, at)
	if w.tick >= _next_think and f.status == Fighter.Status.FREE and w.tick > _guard_until:
		_next_think = w.tick + THINK[level] + rng.randi_range(0, 4)
		_aim_off = deg_to_rad(rng.randfn(0.0, AIM_ERROR[level] * 0.6))
		_think(f, w, g, lag, at)
	var out := InputRecord.new()
	out.move = _plan.move
	out.aim = _aim
	# It squares up when it means to trade blows. Further off, and whenever it
	# has somewhere to be, it runs the way it is going like anybody would.
	out.squared = f.pos2().distance_to(at) < SQUARES_WITHIN and out.move.length() < 0.95 \
		or out.move.length() < 0.2
	if _dodge_at >= 0 and w.tick >= _dodge_at:
		_dodge_at = -1
		out.move = _dodge_way
		out.buttons = InputRecord.MOBILITY
		_plan.move = _dodge_way
		_next_think = w.tick + 14
		_tap = 0
		return out
	out.buttons = _tap
	_tap = 0
	if _guard_from >= 0 and w.tick >= _guard_from and w.tick <= _guard_until:
		out.buttons = InputRecord.GUARD
		out.move *= 0.5
	return out


# --- what it knows ----------------------------------------------------------

## Where the other fighter should be by now, going by where they were.
func _where_now(g: Glimpse, lag: int) -> Vector2:
	if g.status == Fighter.Status.KO or g.status == Fighter.Status.HITSTUN:
		return g.pos + g.vel * minf(lag, 6) * Sim.DT
	return g.pos + g.vel * lag * Sim.DT * 0.85


## Ticks the other fighter can do nothing from now on, as far as it can tell.
func _opening(g: Glimpse, lag: int) -> int:
	match g.status:
		Fighter.Status.HITSTUN:
			return 0 if g.fallen else g.stun - lag
		Fighter.Status.MOVE:
			if g.move_slot == Sim.SLOT_MOBILITY:
				return 0
			return g.total - g.t - lag
	return 0


func _note_blows(f: Fighter, target: Fighter, w: SimWorld) -> void:
	if _last_blow < 0:
		_last_blow = w.tick
	if f.health < _last_health or target.health < _their_health:
		_last_blow = w.tick
		if f.health < _last_health:
			_string_left = 0
			_guard_the_rest(f, target, w)
	_last_health = f.health
	_their_health = target.health


## Caught by the first of several shots: hold the guard up for the others.
func _guard_the_rest(f: Fighter, target: Fighter, w: SimWorld) -> void:
	if target.current == null or target.current_slot != Sim.SLOT_RANGED or int(target.current.data.params.get("count", 1)) < 2:
		return
	if w.tick <= _guard_until or f.breath < 12.0 or rng.randf() > DEFENDS[level]:
		return
	_guard_from = w.tick + _reaction / 2
	_guard_until = w.tick + target.current.settles_at() - target.current.t + 10
	_next_think = maxi(_next_think, _guard_until)


## A perfect guard up close leaves them open, and it knows so without having
## to see it: the guard comes down and a blow goes out.
func _make_it_count(f: Fighter, w: SimWorld, at: Vector2) -> void:
	if f.met_tick <= _met:
		return
	_met = f.met_tick
	if f.pos2().distance_to(at) > CLOSE or rng.randf() > FOLLOWS[level]:
		return
	_open_until = w.tick + LEFT_OPEN
	_guard_until = w.tick + 1
	_next_think = w.tick + 2 + rng.randi_range(0, _reaction / 3)


func _turn_to(f: Fighter, at: Vector2) -> void:
	var to: Vector2 = at - f.pos2()
	if to.length() < 0.05:
		return
	if _aim == Vector2.ZERO:
		_aim = f.facing
	var want: float = to.angle() + _aim_off
	_aim = Vector2.from_angle(rotate_toward(_aim.angle(), want, deg_to_rad(TURN[level])))


# --- defence ----------------------------------------------------------------

## Look at every attack on its way that it has had time to notice, and answer
## each one once.
func _watch_for_attacks(f: Fighter, target: Fighter, w: SimWorld, g: Glimpse, lag: int, at: Vector2) -> void:
	# In the middle of a move there is nothing to be done, until a dodge can
	# get out of it. An attack still on its way when the move ends is answered
	# then.
	var free: bool = f.status == Fighter.Status.FREE or f.status == Fighter.Status.MOVE \
		and f.current_slot != Sim.SLOT_MOBILITY and f.current.t >= f.current.opens_at(Sim.SLOT_MOBILITY)
	for id: int in _answered.keys():
		if w.tick - _answered[id] > 180:
			_answered.erase(id)
			_first_seen.erase(id)
	for e: SimEntity in w.entities:
		var p := e as Projectile
		if p == null or not p.alive or not w.can_hit(p.owner_slot, f):
			continue
		var id: int = p.get_instance_id()
		if not _first_seen.has(id):
			_first_seen[id] = w.tick
		if not free or _answered.has(id) or w.tick - _first_seen[id] < _reaction:
			continue
		var eta: int = _arrival(p, f)
		if eta < 0 or eta > 45:
			continue
		_answered[id] = w.tick
		_answer(f, w, eta, p.hit.breaks_guard, Vector2(p.dir.x, p.dir.y).orthogonal(), p.hit.damage)
	if not free or g.status != Fighter.Status.MOVE or g.move_slot == Sim.SLOT_MOBILITY or g.move_slot == &"":
		return
	# One number for this use of this move: the tick it began.
	var key: int = -(g.tick - g.t) - 1
	if _answered.has(key):
		return
	var gap: float = at.distance_to(f.pos2())
	var lands_in: int = g.startup - g.t - lag
	match g.move_slot:
		Sim.SLOT_HEAVY:
			_answered[key] = w.tick
			if gap < _reach_of(target, Sim.SLOT_HEAVY) + 1.6 and lands_in > 0:
				var side: Vector2 = (f.pos2() - at).orthogonal().normalized() * _strafe
				_answer(f, w, lands_in, true, (side + (f.pos2() - at).normalized() * 0.6).normalized(), 14.0)
		Sim.SLOT_LIGHT:
			_answered[key] = w.tick
			# From further off there is a stone in the air to watch instead.
			if gap < minf(_reach_of(target, Sim.SLOT_LIGHT), CLOSE) + 1.0:
				_answer(f, w, maxi(lands_in, 1), false, Vector2.ZERO, 4.0)
		Sim.SLOT_RANGED:
			_answered[key] = w.tick
			# A thrust behind a rock that is already up: it is coming, and it
			# is best answered before it has left.
			var data: MoveData = target.moves[Sim.SLOT_RANGED].data
			if data.params.has("launch_startup") and w.tick - _rock_warned <= _reaction + 4:
				var flight: int = ceili(maxf(gap - 2.2, 0.0) / (data.speed * Sim.DT))
				var due: int = int(data.params["launch_startup"]) - g.t - lag + flight
				if due > 0:
					_answer(f, w, due, false, (f.pos2() - at).orthogonal().normalized() * _strafe, data.damage)
		Sim.SLOT_SIGNATURE:
			_answered[key] = w.tick
			if rng.randf() < DEFENDS[level]:
				var stops: bool = target.moves[Sim.SLOT_SIGNATURE].data.stands < f.moves[Sim.SLOT_LIGHT].data.damage
				if stops and gap < _light_range(f) and lands_in > _light_lands(f, gap) + 4:
					# Close enough to stop it, and it can be stopped: hit them.
					_tap = InputRecord.LIGHT
					_next_think = w.tick + 8
				elif f.breath > 20.0:
					# Otherwise get away from the middle of it.
					_plan.move = (f.pos2() - at).normalized()
					if _goes_up(f) and lands_in < 16 and rng.randf() < 0.7:
						_plan.move = Vector2.ZERO
					_tap = InputRecord.MOBILITY
					_next_think = w.tick + 20


## Something lands in `eta` ticks. Guard it, meet it exactly, or get out of
## the way; or, at the lower levels, fail to.
func _answer(f: Fighter, w: SimWorld, eta: int, breaks: bool, aside: Vector2, damage: float) -> void:
	if rng.randf() > DEFENDS[level]:
		return
	var can_dash: bool = f.breath >= _cost_of(f, Sim.SLOT_MOBILITY) and aside != Vector2.ZERO
	if breaks or (can_dash and damage > 15.0 and eta > 6 and rng.randf() < 0.45):
		if can_dash:
			# In time for the blow to go through the middle of the dodge.
			var slips: Vector2i = f.moves[Sim.SLOT_MOBILITY].data.slips
			var early: int = rng.randi_range(slips.x + 1, maxi(slips.y - 2, slips.x + 1))
			_dodge_at = w.tick + maxi(0, eta - early)
			_dodge_way = aside if rng.randf() < 0.5 or breaks else -aside
			if _goes_up(f) and rng.randf() < 0.3:
				_dodge_way = Vector2.ZERO
			_next_think = _dodge_at + 1
		elif aside != Vector2.ZERO:
			_plan.move = aside
			_next_think = w.tick + 12
		return
	if f.breath < 12.0:
		return
	if eta > 1 and rng.randf() < PERFECT[level]:
		_guard_from = maxi(w.tick, w.tick + eta - rng.randi_range(2, Fighter.PERFECT_TICKS - 1))
	else:
		_guard_from = w.tick + maxi(0, eta - rng.randi_range(8, 14))
	_guard_until = w.tick + eta + rng.randi_range(4, 10)
	_next_think = maxi(_next_think, _guard_until)


## Thrown: roll up on landing, away from whoever threw it, or lie there.
func _mind_the_landing(f: Fighter, w: SimWorld, at: Vector2) -> void:
	if f.vel.y >= 0.0 or f.pos.y > 0.5 or _fell == f.last_hit_tick:
		return
	_fell = f.last_hit_tick
	if rng.randf() < ROLLS_UP[level] and f.breath >= _cost_of(f, Sim.SLOT_MOBILITY):
		var away: Vector2 = (f.pos2() - at).normalized()
		_dodge_way = (away + away.orthogonal() * rng.randf_range(-1.2, 1.2)).normalized()
		_dodge_at = w.tick


## A dodge that can end in a blow does, when it brings them within reach.
func _kick_out_of_it(f: Fighter, w: SimWorld, at: Vector2) -> void:
	var data: MoveData = f.current.data
	var off: Vector2 = at - f.pos2()
	var began: int = w.tick - f.current.t
	if data.damage <= 0.0 or _followed == began or off.dot(f.facing) < off.length() * 0.8 \
			or off.length() > data.radius + 1.8:
		return
	_followed = began
	if rng.randf() < FOLLOWS[level]:
		_tap = InputRecord.LIGHT


## A blow has landed: what comes next, while they are still reeling.
func _follow_up(f: Fighter, w: SimWorld, at: Vector2) -> void:
	var began: int = w.tick - f.current.t
	if f.current_slot == Sim.SLOT_MOBILITY and f.current.data.damage > 0.0 and f.clean and f.current.phase() == 2:
		_tap = InputRecord.LIGHT
		return
	if _followed == began or f.current_slot == Sim.SLOT_MOBILITY or f.current_slot == Sim.SLOT_SIGNATURE:
		return
	_followed = began
	if rng.randf() > FOLLOWS[level]:
		return
	var d: float = at.distance_to(f.pos2())
	if not _throws_stone(f):
		_tap = _next_link(f, w, d)
		if _tap == 0 and d > 3.0 and _jumps_in(f, w, d):
			# Thrown out of reach: go after them.
			_dodge_at = w.tick
			_dodge_way = (at - f.pos2()).normalized()
		if _tap != 0:
			_next_think = w.tick + 12
		return
	var special: bool = f.moves.has(Sim.SLOT_RANGED) and _affords(f, w, Sim.SLOT_RANGED)
	if f.moves.has(Sim.SLOT_SIGNATURE) and f.focus >= f.moves[Sim.SLOT_SIGNATURE].data.focus_cost \
			and d < 3.0 and f.current_slot != Sim.SLOT_LIGHT and rng.randf() < 0.5:
		_tap = InputRecord.SIGNATURE
	elif f.current_slot == Sim.SLOT_LIGHT:
		if f.string_step + 1 < f.current.blows() and d < _light_range(f):
			_tap = InputRecord.LIGHT
			_string_left = maxi(0, _string_left - 1)
		elif special and _special_is_free(f):
			_tap = InputRecord.RANGED
		elif d < 3.0 and _heavy_lands(f, d) and rng.randf() < 0.35 and _affords(f, w, Sim.SLOT_HEAVY):
			_tap = InputRecord.HEAVY
	elif f.current_slot == Sim.SLOT_HEAVY and special:
		_tap = InputRecord.RANGED
	if _tap != 0:
		_next_think = w.tick + 12


## What to press next out of the move in progress: anything that may follow it,
## can be paid for and would reach, the likeliest being more of the string.
func _next_link(f: Fighter, w: SimWorld, d: float) -> int:
	var chances: Dictionary[int, float] = {}
	var now: MoveBehaviour = f.current
	if now.leads_to(Sim.SLOT_LIGHT) and d < _light_range(f):
		chances[InputRecord.LIGHT] = 3.0 if f.current_slot == Sim.SLOT_LIGHT else 1.2
	if now.leads_to(Sim.SLOT_HEAVY) and _heavy_lands(f, d) and _affords(f, w, Sim.SLOT_HEAVY):
		chances[InputRecord.HEAVY] = 1.2
	if now.leads_to(Sim.SLOT_RANGED) and _affords(f, w, Sim.SLOT_RANGED) and d < 14.0:
		chances[InputRecord.RANGED] = 0.8
	if f.moves.has(Sim.SLOT_SIGNATURE) and now.leads_to(Sim.SLOT_SIGNATURE):
		var big: MoveData = f.moves[Sim.SLOT_SIGNATURE].data
		if f.focus >= big.focus_cost and d < big.reach - 0.5 and f.landed:
			chances[InputRecord.SIGNATURE] = 0.8
	var all: float = 0.0
	for button: int in chances:
		all += chances[button]
	var pick: float = rng.randf() * all
	for button: int in chances:
		pick -= chances[button]
		if pick <= 0.0:
			if button == InputRecord.LIGHT:
				_string_left = maxi(0, _string_left - 1)
			return button
	return 0


## Whether its dodge is a way in: it ends in a blow and covers the ground.
func _jumps_in(f: Fighter, w: SimWorld, d: float) -> bool:
	var data: MoveData = f.moves[Sim.SLOT_MOBILITY].data
	return data.damage > 0.0 and d < data.reach and _affords(f, w, Sim.SLOT_MOBILITY)


## Whether it fights by going forward: a close attack that carries it there.
static func _presses(f: Fighter) -> bool:
	return f.moves[Sim.SLOT_LIGHT].data.params.has("carries")


## Whether its dodge with the stick at rest goes up out of reach.
static func _goes_up(f: Fighter) -> bool:
	return f.moves[Sim.SLOT_MOBILITY].data.params.has("updraft")


## Whether its shot can be sent round by one side or the other.
static func _bends(f: Fighter) -> bool:
	return f.moves[Sim.SLOT_RANGED].data.params.has("bend_degrees")


## Whether its special is two buttons' work: raise a rock, then send it.
static func _throws_stone(f: Fighter) -> bool:
	return f.moves.has(Sim.SLOT_RANGED) and f.moves[Sim.SLOT_RANGED].data.params.has("launch_startup")


## Ticks until a shot reaches the fighter, or -1 when it will miss.
static func _arrival(p: Projectile, f: Fighter) -> int:
	if p.curve != 0.0:
		return _arrival_bending(p, f)
	var off: Vector2 = f.pos2() - Vector2(p.pos.x, p.pos.z)
	var along: float = off.dot(p.dir)
	if along < 0.0 or absf(off.cross(p.dir)) > p.radius + Fighter.RADIUS + 0.35:
		return -1
	var ticks: int = roundi((along - p.radius - Fighter.RADIUS) / (p.speed * Sim.DT))
	return ticks if ticks <= p.ticks_left + 2 else -1


## The same for one that is still bending: followed the way it will go.
static func _arrival_bending(p: Projectile, f: Fighter) -> int:
	var at := Vector2(p.pos.x, p.pos.z)
	var way: Vector2 = p.dir
	for tick: int in mini(p.ticks_left, 60):
		if p.bends_for == 0 or tick < p.bends_for:
			way = way.rotated(p.curve)
		at += way * p.speed * Sim.DT
		if at.distance_to(f.pos2()) < p.radius + Fighter.RADIUS + 0.35:
			return tick
	return -1


# --- offence ----------------------------------------------------------------

func _think(f: Fighter, w: SimWorld, g: Glimpse, lag: int, at: Vector2) -> void:
	_plan = InputRecord.new()
	_pick_mood(f, w)
	var off: Vector2 = at - f.pos2()
	var d: float = maxf(off.length(), 0.01)
	var clear: bool = w.collision.segment_clear(f.pos2(), at, Fighter.CHEST)
	var opening: int = maxi(_opening(g, lag), _open_until - w.tick)
	var guarding: bool = g.guarding and g.status == Fighter.Status.FREE
	# Someone getting up cannot be hit yet.
	var untouchable: bool = g.fallen or g.safe > lag
	var press: float = 1.0 if _mood == Mood.PRESS else 0.0
	var stone: float = 1.0 if _mood == Mood.STONEWORK else 0.0
	# A loose rock next to them can be sent faster than anyone reacts from
	# close by. Seeing it stand there is the warning.
	# When it is suddenly gone, it is in the air: the warning stands until the
	# bot has had time to see that.
	if _rock_ready(w, at):
		_rock_warned = w.tick
	var rock_near: bool = level != Level.EASY and w.tick - _rock_warned <= _reaction + 4
	var score: Dictionary[Act, float] = {Act.MOVE: 0.40}

	if clear and d < _light_range(f) and not untouchable:
		# Up close it is the start of a string; from further off it is thrown
		# on the run, to keep them busy while the gap closes.
		var near: float = 1.0 - clampf((d - _arms_length(f)) / 5.0, 0.0, 1.0)
		score[Act.LIGHT] = lerpf(0.36, 0.52, near) + press * 0.15 + (0.3 if opening > _light_lands(f, d) else 0.0) \
			- (0.35 if guarding else 0.0) + (0.25 if _string_left > 0 else 0.0) \
			- (0.4 * (1.0 - near) if rock_near else 0.0)
	if _heavy_lands(f, d) and not untouchable and _affords(f, w, Sim.SLOT_HEAVY):
		score[Act.HEAVY] = 0.30 + press * 0.08 + (0.5 if guarding else 0.0) \
			+ (0.6 if opening >= _startup_of(f, Sim.SLOT_HEAVY) - 3 else 0.0)
	_score_special(score, f, w, at, d, clear, opening, guarding, untouchable, stone)
	if f.moves.has(Sim.SLOT_SIGNATURE):
		var big: MoveData = f.moves[Sim.SLOT_SIGNATURE].data
		if f.focus >= big.focus_cost and d < big.reach + Fighter.RADIUS - 0.4:
			score[Act.SIGNATURE] = 0.30 + (0.5 if opening >= big.startup - 12 else 0.0) \
				+ (0.22 if g.fallen or d > 4.0 else -0.25)
	if f.breath > 55.0 and clear and not rock_near and ((press > 0.0 and d > 5.0 and d < 10.0) or (d < 2.0 and _mood == Mood.STONEWORK)):
		score[Act.DASH] = 0.42 + (0.12 if d > 5.0 and _jumps_in(f, w, d) else 0.0)
	if (d < 4.0 or (rock_near and d < 7.0)) and f.breath > 25.0 and opening <= 0:
		# Up close nobody reacts to a light in time. Guard on a hunch, more so
		# after being hit.
		score[Act.GUARD] = 0.40 + (0.10 if f.health < f.max_health * 0.4 else 0.0) \
			+ (0.15 if w.tick - f.last_hit_tick < 40 else 0.0) - press * 0.08 + (0.22 if rock_near else 0.0)

	if w.tick < _rest_until and _string_left <= 0:
		# Catching its breath: only a real opening is worth it.
		for act: Act in [Act.LIGHT, Act.HEAVY, Act.SEND, Act.SIGNATURE, Act.DASH, Act.RAISE]:
			if score.has(act) and opening < 12:
				score[act] -= 0.45

	var best: Act = Act.MOVE
	var best_score: float = -INF
	for act: Act in score:
		var s: float = score[act] + rng.randfn(0.0, 0.07)
		if s > best_score:
			best_score = s
			best = act
	if rng.randf() < MISTAKES[level]:
		best = score.keys()[rng.randi_range(0, score.size() - 1)]
	_do(best, f, w, at, d, clear)
	_mind_the_floor(f, w, off)


## The special is one button for most trades. For a Stonewright it is two
## different ideas: raise a rock, or send one that is already loose.
func _score_special(score: Dictionary[Act, float], f: Fighter, w: SimWorld, at: Vector2, d: float, clear: bool,
		opening: int, guarding: bool, untouchable: bool, stone: float) -> void:
	if not f.moves.has(Sim.SLOT_RANGED):
		return
	var data: MoveData = f.moves[Sim.SLOT_RANGED].data
	if not _special_is_free(f):
		_rock_since = w.tick
	if _special_is_free(f):
		if untouchable or not _line_for_rock(f, w, at):
			return
		var flight: int = int(data.params.get("launch_startup", data.startup)) + ceili(d / (data.speed * Sim.DT))
		score[Act.SEND] = 0.22 + 0.26 * clampf((10.0 - d) / 6.0, 0.0, 1.0) + (0.5 if opening >= flight - 6 else 0.0) \
			+ 0.004 * minf(w.tick - _rock_since, 60.0) - (0.2 if guarding else 0.0)
	elif _affords(f, w, Sim.SLOT_RANGED) and d < 22.0:
		if data.params.has("launch_startup"):
			if d > 3.2:
				score[Act.RAISE] = 0.24 + stone * 0.24 + (0.08 if d > 5.0 else 0.0) - (0.2 if f.breath < 55.0 else 0.0) \
					- (0.16 if w.tick - _rock_warned <= _reaction + 4 else 0.0)
		elif (clear or (_bends(f) and d < 14.0)) and not untouchable:
			score[Act.SEND] = (0.36 if _presses(f) else 0.44) + stone * 0.15 + 0.2 * clampf((12.0 - d) / 9.0, 0.0, 1.0) - (0.2 if guarding else 0.0)


func _do(act: Act, f: Fighter, w: SimWorld, at: Vector2, d: float, clear: bool) -> void:
	if act == Act.LIGHT and _string_left <= 0 and w.tick - _last_string > 60:
		_string_left = 3
		_last_string = w.tick
	_string_left = maxi(0, _string_left - 1) if act == Act.LIGHT else 0
	if act in [Act.LIGHT, Act.HEAVY, Act.SEND, Act.SIGNATURE] and _string_left <= 0:
		_rest_until = w.tick + rng.randi_range(REST_LEAST[level], REST_MOST[level])
	match act:
		Act.LIGHT:
			_tap = InputRecord.LIGHT
			_next_think = w.tick + f.moves[Sim.SLOT_LIGHT].settles_at() + Links.LEAST
			_plan.move = (at - f.pos2()).normalized() if d > _arms_length(f) else (at - f.pos2()).normalized() * 0.4
			if f.moves[Sim.SLOT_LIGHT].data.params.has("step_degrees") and d < SQUARES_WITHIN:
				# Its lights go round them, the way it is already circling.
				_plan.move = (_plan.move * 0.6 + (at - f.pos2()).normalized().orthogonal() * _strafe * 0.7).limit_length(0.9)
		Act.HEAVY:
			_tap = InputRecord.HEAVY
		Act.RAISE, Act.SEND:
			_tap = InputRecord.RANGED
			if _bends(f):
				# Leant out to one side until it has left the hand, and straight
				# now and then so that nobody learns which.
				_plan.move = (at - f.pos2()).normalized().orthogonal() * (_strafe if rng.randf() < 0.7 else 0.0)
				_next_think = w.tick + f.moves[Sim.SLOT_RANGED].data.startup + 2
		Act.SIGNATURE:
			_tap = InputRecord.SIGNATURE
		Act.DASH:
			_tap = InputRecord.MOBILITY
			_plan.move = (at - f.pos2()).normalized() if d > 4.0 else -(at - f.pos2()).normalized()
		Act.GUARD:
			_guard_from = w.tick
			_guard_until = w.tick + rng.randi_range(14, 34)
			_plan.move = _walk(f, w, at, d, clear) * 0.6
		_:
			_plan.move = _walk(f, w, at, d, clear)


## Moods last two to four seconds. Being short of breath sends it back to
## stonework, being ahead or bored sends it forward.
func _pick_mood(f: Fighter, w: SimWorld) -> void:
	if w.tick - _last_blow > PATIENCE and _mood != Mood.PRESS:
		_mood_until = 0
	if w.tick < _mood_until:
		return
	_mood_until = w.tick + rng.randi_range(110, 240)
	var press: float = 1.5 + (0.6 if f.health > _their_health + 15.0 else 0.0) + (3.0 if w.tick - _last_blow > PATIENCE else 0.0)
	var spar: float = 1.1
	var stone: float = 0.7 + (1.2 if f.breath < 35.0 else 0.0)
	if _presses(f):
		# Nothing to be won at a distance.
		press *= 1.6
		stone *= 0.4
	var roll: float = rng.randf() * (press + spar + stone)
	_mood = Mood.PRESS if roll < press else (Mood.SPAR if roll < press + spar else Mood.STONEWORK)


# --- footwork ---------------------------------------------------------------

func _walk(f: Fighter, w: SimWorld, at: Vector2, d: float, clear: bool) -> Vector2:
	var to: Vector2 = (at - f.pos2()) / d
	if rng.randf() < 0.12:
		_strafe = -_strafe
	if _stuck(f, w):
		_strafe = -_strafe
	var hide: Vector2 = _behind_stone(f, w, at, d)
	if hide != Vector2.INF:
		return _round_things(f, w, hide)
	var ideal: float = 3.6 if _presses(f) else 4.6
	match _mood:
		Mood.PRESS:
			ideal = _arms_length(f) - 0.5
		Mood.STONEWORK:
			ideal = 7.0
	var side: Vector2 = to.orthogonal() * _strafe
	if not clear:
		return _round_things(f, w, at)
	if w.tick < _rest_until and _mood == Mood.PRESS:
		# Step back out of reach between exchanges.
		ideal = _arms_length(f) + 1.3
	var gap: float = d - ideal
	var inward: float = clampf(gap / 1.6, -1.0, 1.0)
	var around: float = 0.85 if absf(gap) < 2.0 else 0.35
	if level != Level.EASY and d > 3.0 and w.tick - _rock_warned <= _reaction + 4:
		# Not straight down the line of a rock that is ready to be sent.
		around = 0.85
		inward *= 0.5
	return (to * inward + side * around).limit_length(1.0)


## With a rock standing ready for the other fighter, and a stone close by,
## the place behind that stone.
func _behind_stone(f: Fighter, w: SimWorld, at: Vector2, d: float) -> Vector2:
	if w.tick < _hide_until:
		return _hide_at
	_hide_at = Vector2.INF
	if d < 5.0 or _mood == Mood.PRESS or rng.randf() > USES_COVER[level] * 0.5:
		return Vector2.INF
	if not _rock_ready(w, at):
		return Vector2.INF
	var nearest: float = 5.0
	for c: Cover in w.covers():
		if not c.is_solid() or c.obstacle.height < Fighter.CHEST:
			continue
		var away: Vector2 = (c.obstacle.center - at).normalized()
		var spot: Vector2 = c.obstacle.center + away * (c.obstacle.radius + 0.8)
		var far: float = spot.distance_to(f.pos2())
		if far < nearest and spot.length() < w.collision.arena_radius - 0.8:
			nearest = far
			_hide_at = spot
	if _hide_at != Vector2.INF:
		_hide_until = w.tick + rng.randi_range(40, 80)
	return _hide_at


## A loose rock stands next to that place, ready to be sent.
func _rock_ready(w: SimWorld, at: Vector2) -> bool:
	for c: Cover in w.covers():
		if c.is_solid() and not c.rooted and c.kind in [Cover.Kind.RAISED, Cover.Kind.BOULDER] \
				and c.obstacle.center.distance_to(at) < 3.0 + c.obstacle.radius:
			return true
	return false


## Straight at a place, or round whatever stands in the way.
func _round_things(f: Fighter, w: SimWorld, goal: Vector2) -> Vector2:
	var way: Vector2 = goal - f.pos2()
	if way.length() < 0.35:
		return Vector2.ZERO
	var dir: Vector2 = way.normalized()
	var look: float = minf(way.length(), 3.5)
	var met: Dictionary = w.collision.sweep_circle(f.pos2(), f.pos2() + dir * look, Fighter.RADIUS, 0.0)
	if met.is_empty() or met.get("obstacle") == null:
		return dir
	var past: Vector2 = dir.orthogonal()
	var middle: Vector2 = (met["obstacle"] as CollisionWorld.Obstacle).center - f.pos2()
	var bend: float = -signf(past.dot(middle))
	if absf(past.dot(middle)) < 0.15:
		bend = _strafe
	return (dir * 0.35 + past * bend).normalized()


func _stuck(f: Fighter, w: SimWorld) -> bool:
	if _stuck_from == Vector2.INF or f.pos2().distance_to(_stuck_from) > 0.6:
		_stuck_from = f.pos2()
		_stuck_since = w.tick
		return false
	if w.tick - _stuck_since > 50:
		_stuck_since = w.tick
		return true
	return false


# --- the moves it has -------------------------------------------------------

## Where it likes to trade blows from: close, or at the end of a long lash.
func _arms_length(f: Fighter) -> float:
	var data: MoveData = f.moves[Sim.SLOT_LIGHT].data
	return minf(_light_range(f), CLOSE if f.moves[Sim.SLOT_LIGHT] is ProjectileMove or data.reach < 4.0 else LASH)


func _light_range(f: Fighter) -> float:
	return _reach_of(f, Sim.SLOT_LIGHT) + _carries(f, Sim.SLOT_LIGHT) + Fighter.RADIUS - 0.15


## Ticks from pressing light until it reaches someone `d` metres off.
func _light_lands(f: Fighter, d: float) -> int:
	var data: MoveData = f.moves[Sim.SLOT_LIGHT].data
	return data.startup + (ceili(maxf(d - 1.0, 0.0) / (data.speed * Sim.DT)) if f.moves[Sim.SLOT_LIGHT] is ProjectileMove else 0)


func _heavy_lands(f: Fighter, d: float) -> bool:
	if not f.moves.has(Sim.SLOT_HEAVY):
		return false
	var data: MoveData = f.moves[Sim.SLOT_HEAVY].data
	if data.params.has("slab_height"):
		# It comes up at one spot ahead, not all the way there.
		return absf(d - data.reach) < data.radius + 0.2
	return d < data.reach + _carries(f, Sim.SLOT_HEAVY) + Fighter.RADIUS - 0.2


func _affords(f: Fighter, w: SimWorld, slot: StringName) -> bool:
	return f.breath >= _cost_of(f, slot) * w.ground.breath_scale(f) + 2.0


## A clear way from the loose rock to the other fighter. Raised stone in the
## way does not matter, the rock breaks it; a pillar or a wall does.
func _line_for_rock(f: Fighter, w: SimWorld, at: Vector2) -> bool:
	if absf(_aim.angle_to(at - f.pos2())) > deg_to_rad(14.0):
		return false
	var met: Dictionary = w.collision.sweep_circle(f.pos2() + _aim * 1.6, at, 0.4, Fighter.CHEST)
	if met.is_empty() or met.get("obstacle") == null:
		return true
	var stone := (met["obstacle"] as CollisionWorld.Obstacle).owner as Cover
	return stone != null and stone.kind == Cover.Kind.RAISED


## Metres the body goes with a blow, less a little for luck.
static func _carries(f: Fighter, slot: StringName) -> float:
	return float(f.moves[slot].data.params.get("carries", 0.0)) * 0.75


static func _reach_of(f: Fighter, slot: StringName) -> float:
	return f.moves[slot].data.reach if f.moves.has(slot) else 2.0


static func _startup_of(f: Fighter, slot: StringName) -> int:
	return f.moves[slot].data.startup if f.moves.has(slot) else 10


static func _cost_of(f: Fighter, slot: StringName) -> float:
	return f.moves[slot].data.breath_cost if f.moves.has(slot) else 0.0
