class_name Fighter
extends Node3D
## One combatant. All gameplay state lives in plain variables stepped by
## SimWorld; the node only carries the drawing. A fighter never reads a
## controller: it consumes one InputRecord a tick from its InputSource, which
## is how players, bots, replays and the network all drive the same code.

enum Status { FREE, MOVE, HITSTUN, KO }

signal hit_received(hit: HitInfo, result: HitInfo.Result)
signal knocked_out(fighter: Fighter)

# Body. Identical for every look, by design.
const RADIUS: float = 0.45
const HEIGHT: float = 1.8
const CHEST: float = 1.1

# Starting values from the design bible. Every one is there to be tuned.
const WALK_SPEED: float = 6.0
const GRAVITY: float = 30.0
const KNOCK_DECEL: float = 25.0
const MAX_HEALTH: float = 100.0
const MAX_BREATH: float = 100.0
const MAX_FOCUS: float = 100.0
const BREATH_REGEN: float = 20.0 / Sim.TICK_RATE
const BREATH_DELAY: int = 30
const GUARD_REDUCTION: float = 0.7
const GUARD_MOVE_SCALE: float = 0.35
const GUARD_HOLD_DRAIN: float = 6.0 / Sim.TICK_RATE
const GUARD_BREATH_PER_BLOCKED: float = 1.0
const GUARD_BREAK_STUN: int = 45
const GUARD_PUSH_SCALE: float = 0.25
## A press waits this long for its turn. One made after the blow in progress
## has gone out waits until that move opens up, however long that is.
const BUFFER_TICKS: int = 10
## A light pressed within this many ticks of the last one's full length is the
## next blow of the string.
const STRING_TICKS: int = 24
## Raising the guard this many ticks or fewer before a blow is a perfect
## guard: no damage and no breath. Tapping the button over and over does not
## earn one, because the guard must have been down for a while first.
const PERFECT_TICKS: int = 6
const PERFECT_REST: int = 20
## The body faces where it walks and comes round to a new direction in an
## easy turn: this share of what is left each tick, between the least and the
## most degrees. An about-turn takes about a third of a second.
const TURN_SHARE: float = 0.22
const TURN_LEAST: float = 4.0
const TURN_MOST: float = 16.0
## An attack and the guard go where the player aims at once. The drawing
## swings round to it by this many degrees a tick.
const DRAWN_TURN: float = 36.0
## After an attack the body stays square to the aim for this long, so blows
## that follow each other do not have it turning to and fro.
const SQUARE_TICKS: int = 14
## Walking off out of a move, the body swings into the walk almost at once.
const WALKED_OFF_TICKS: int = 3
## Getting up to a walk and stopping again, in metres a second each second:
## 0.15 s and 0.1 s for a Stonewright.
const SPEED_UP: float = 37.0
const SLOW_DOWN: float = 55.0
## Going the same way for this many ticks turns a walk into a run. A dash
## runs straight on, an attack thrown forwards on the move keeps the pace, and
## being hit, planting the feet or throwing over the shoulder ends it. With
## the body held square to the aim, backwards and sideways stay a walk.
const RUN_UP: int = 24
const RUN_SCALE: float = 1.36
## A move that lets the feet go at least this fast does not break a run.
const RUN_KEPT: float = 0.5
## Running into a planted move ends in a skid that slows by this much, in
## metres a second each second.
const SKID: float = 30.0
## Someone knocked into stone or the arena wall at this speed or more hits it
## hard: damage, off their feet, a longer daze, and the stone cracks too.
const SLAM_SPEED: float = 7.0
const SLAM_DAMAGE: float = 4.0
const SLAM_STUN: int = 12
const SLAM_STONE: float = 18.0
## Coming down this fast puts them on their back: they lie there this many
## ticks, where nothing can hit them, unless they roll up out of it.
const HARD_LANDING: float = 7.0
const FLOORED: int = 16
## Ticks nothing can hit a fighter who was launched and is getting up. It
## ends early if they attack.
const GETUP_TICKS: int = 20
## Blows taken without getting a breath in between hurt less from the fourth
## on: this much less each, down to the least share.
const COMBO_FREE: int = 3
const COMBO_LESS: float = 0.12
const COMBO_LEAST: float = 0.4
## Someone hit while they are in the air is popped up again, a little less
## each time, so the same flight cannot go on for ever.
const JUGGLE_POP: float = 6.5
const JUGGLE_LESS: float = 0.8
## Slipping past a blow in a dodge gives back this much breath and focus.
const SLIP_BREATH: float = 15.0
const SLIP_FOCUS: float = 6.0
## Walking pace of someone who has been slowed.
const SLOWED: float = 0.7
## The bible fills the bar at 80 points, 1 for each point dealt and 0.5 for
## each taken. The bar here is 100 long, so both are a quarter more.
const FOCUS_PER_DEALT: float = 1.25
const FOCUS_PER_TAKEN: float = 0.625

var slot: int = 0
var team: int = 0
var display_name: String = "Fighter"
var element: ElementDef
var look: LookRecord = LookRecord.new()
var input_source: InputSource
var world: SimWorld
## False during countdowns and after a round ends.
var control_enabled: bool = true

var pos: Vector3 = Vector3.ZERO
var vel: Vector3 = Vector3.ZERO
var knock: Vector2 = Vector2.ZERO
## Walking speed carried over while sliding to a stop on wet ground.
var glide: Vector2 = Vector2.ZERO
var facing: Vector2 = Vector2(0, -1)
## A full bar in this match (MatchConfig.health).
var max_health: float = MAX_HEALTH
var health: float = MAX_HEALTH
var breath: float = MAX_BREATH
var focus: float = 0.0
var status: Status = Status.FREE
var guarding: bool = false
## Ticks the guard has been up, and how long it was down before (capped).
var guard_ticks: int = 0
var guard_rest: int = PERFECT_REST
## Launched off their feet, and not yet up again.
var fallen: bool = false
## Slot of whoever's blow they are reeling from, or -1.
var thrown_by: int = -1
## The attack in progress has hit someone, or the dodge in progress has let a
## blow go by: what follows may come at once (see MoveBehaviour.opens_at).
var landed: bool = false
## The same, and nobody's guard was in the way of it.
var clean: bool = false
## Which blow of the light string this is or was, from 0, and the ticks left
## in which another light is the next one.
var string_step: int = 0
var string_ticks: int = 0
## Blows taken in a row without being free in between, and which use of which
## move the last one was: a volley counts once.
var combo: int = 0
var combo_use: int = -1
## The move in progress was begun at a run and lets the feet go on.
var in_stride: bool = false
## 0 walking, RUN_UP at a full run.
var run_ticks: int = 0
## Ticks left of staying square to the aim after an attack.
var square_ticks: int = 0
var stun_ticks: int = 0
var hit_pause: int = 0
var invulnerable_ticks: int = 0
## Ticks for which steam does not hide this fighter: they attacked or were hit.
var shown_ticks: int = 0
## Ticks left of walking at SLOWED pace.
var slow_ticks: int = 0
## Being carried round somebody (see go_round): their slot, the ticks left and
## in all, the turn left, and how far from them it ends.
var round_slot: int = -1
var round_ticks: int = 0
var round_count: int = 0
var round_turn: float = 0.0
var round_far: float = 0.0

## How this trade's moves join up.
var links: Links = Links.new()
var moves: Dictionary[StringName, MoveBehaviour] = {}
var cooldowns: Dictionary[StringName, int] = {}
var current: MoveBehaviour
var current_slot: StringName = &""
## This tick's input, already quantized.
var input: InputRecord = InputRecord.new()
## The same input as its five wire bytes, for recording and sending.
var input_bytes: PackedByteArray = InputRecord.new().encode()
## Tick of the last hit taken and its element, for the rig's rim flash.
var last_hit_tick: int = -1000
## When this fighter last met a blow with a perfect guard.
var met_tick: int = -1000
var last_hit_element: StringName = &""
## The way the last blow pushed (world) and its damage, for the drawing.
var blow_dir: Vector2 = Vector2.ZERO
var blow_power: float = 0.0

var _prev_buttons: int = 0
var _buffer_slot: StringName = &""
var _buffer_ticks: int = 0
## The press being tried has already been answered with a no.
var _said_no: bool = false
var _breath_delay: int = 0
var _pause_tick: int = -1


func set_element(def: ElementDef) -> void:
	element = def
	moves.clear()
	cooldowns.clear()
	links = def.links.new() if def != null and def.links != null else Links.new()
	if def == null:
		return
	for move_slot: StringName in def.moves:
		var data: MoveData = def.moves[move_slot]
		var script: Script = data.behaviour if data.behaviour != null else _default_behaviour(move_slot)
		if script == null:
			continue
		var b: MoveBehaviour = script.new()
		b.setup(self, data)
		moves[move_slot] = b
		cooldowns[move_slot] = 0


func pos2() -> Vector2:
	return Vector2(pos.x, pos.z)


func set_pos2(p: Vector2) -> void:
	pos.x = p.x
	pos.z = p.y


func chest() -> Vector3:
	return pos + Vector3(0, CHEST, 0)


func is_knocked_out() -> bool:
	return status == Status.KO


func is_grounded() -> bool:
	return pos.y <= 0.0


## Their feet are on the floor, so what lies there matters to them.
func treads() -> bool:
	return is_grounded() and not (status == Status.MOVE and current != null and current.flies())


## Which of the three effect looks this fighter's moves should use:
## 0 clean, 1 rough (under a quarter health), 2 bright core (full focus).
func effect_state() -> int:
	if focus >= MAX_FOCUS:
		return 2
	return 1 if health < max_health * 0.25 else 0


## How much faster than a walk they are going, 1 to RUN_SCALE.
func run_scale() -> float:
	return lerpf(1.0, RUN_SCALE, float(run_ticks) / RUN_UP)


func is_running() -> bool:
	return run_ticks >= RUN_UP / 2


## The body is held to the aim while the feet walk any way they like: the
## lock is on, the guard is up, or an attack has only just ended.
func is_squared() -> bool:
	return guarding or status == Status.MOVE and current_slot != Sim.SLOT_MOBILITY \
		or input.squared or square_ticks > 0


## Nothing can hit them right now: getting up, or in the thick of a dodge.
func is_untouchable() -> bool:
	return invulnerable_ticks > 0 or is_slipping()


func is_slipping() -> bool:
	return status == Status.MOVE and current != null and current.slips()


## The nearest enemy they can see within `degrees` of the way they face and
## `distance` metres, or null.
func in_front(distance: float, degrees: float) -> Fighter:
	var best: Fighter = null
	for enemy: Fighter in world.enemies_of(self):
		var off: Vector2 = enemy.pos2() - pos2()
		if off.length() <= distance and absf(facing.angle_to(off)) <= deg_to_rad(degrees) \
				and not world.ground.hides(enemy, self):
			best = enemy
			distance = off.length()
	return best


func walk_speed() -> float:
	return WALK_SPEED * (element.walk_speed_scale if element != null else 1.0) \
		* (world.ground.walk_scale(self) if world != null else 1.0) \
		* (SLOWED if slow_ticks > 0 else 1.0)


func slow(ticks: int) -> void:
	slow_ticks = maxi(slow_ticks, ticks)


## Carry this fighter round `about` through `turn` radians (positive the way
## Vector2.rotated turns), ending `far` metres from them and looking at them.
## It is real movement: stone stops it and a blow ends it, and whatever they
## do meanwhile goes with it.
func go_round(about: Fighter, turn: float, ticks: int, far: float) -> void:
	round_slot = about.slot
	round_turn = turn
	round_ticks = ticks
	round_count = ticks
	round_far = far


## Ask the input source for this tick's record. Called by SimWorld for every
## fighter before any of them steps.
func gather_input() -> InputRecord:
	var raw := InputRecord.new()
	if control_enabled and status != Status.KO and input_source != null and world != null:
		raw = input_source.sample(self, world)
	# Everything goes through the wire format, so local play, replays and
	# network play consume exactly the same numbers.
	input_bytes = raw.encode()
	input = InputRecord.decode(input_bytes)
	input.move = input.move.limit_length(1.0)
	return input


func sim_step() -> void:
	# Presses made during a hit pause still count; they wait in the buffer.
	var pressed: int = input.buttons & ~_prev_buttons
	_prev_buttons = input.buttons
	if hit_pause > 0:
		_note_presses(pressed, false)
		# A pause set this tick starts counting next tick, so attacker and
		# target freeze for the same length whatever their slot order.
		if world == null or _pause_tick != world.tick:
			hit_pause -= 1
		return
	if invulnerable_ticks > 0:
		invulnerable_ticks -= 1
	if shown_ticks > 0:
		shown_ticks -= 1
	if slow_ticks > 0:
		slow_ticks -= 1
	for s: StringName in cooldowns:
		if cooldowns[s] > 0:
			cooldowns[s] -= 1
	_note_presses(pressed)
	if string_ticks > 0 and status != Status.MOVE:
		string_ticks -= 1
	for b: MoveBehaviour in moves.values():
		if b != current:
			b.idle_step()

	var control := Vector2.ZERO
	var was_guarding: bool = guarding
	guarding = false
	match status:
		Status.KO:
			pass
		Status.HITSTUN:
			run_ticks = 0
			stun_ticks = maxi(0, stun_ticks - 1)
			# Whoever was launched lands first, then gets up out of reach.
			if fallen and is_grounded() and _roll_up():
				pass
			elif stun_ticks <= 0 and (not fallen or is_grounded()):
				_recover()
				if input.is_down(InputRecord.GUARD):
					# Held through the daze it comes up at once, against the rest
					# of a volley. That is no feat of timing.
					guard_rest = 0
		Status.MOVE:
			if current.tracks_aim():
				_square_up()
			var still: bool = current.step(input, pressed)
			# A blow met by a perfect guard can put them off this very tick.
			if current != null:
				control = current.control_velocity(input)
				var square: int = _cut_short() if still else SQUARE_TICKS
				if square >= 0:
					var ahead: int = links.head_start(current, _buffer_slot) if _buffer_ticks > 0 else 0
					_end_move(square)
					if _start_buffered():
						current.t = ahead
						control = current.control_velocity(input)
		Status.FREE:
			square_ticks = maxi(square_ticks - 1, 0)
			if _start_buffered():
				# An attack comes straight out of the guard too.
				control = current.control_velocity(input)
			elif input.is_down(InputRecord.GUARD) and breath > 0.0 and is_grounded():
				guarding = true
				_square_up()
				if not was_guarding:
					guard_ticks = 0
				guard_ticks = mini(guard_ticks + 1, 250)
				breath = maxf(0.0, breath - GUARD_HOLD_DRAIN)
				_breath_delay = BREATH_DELAY
				run_ticks = 0
				control = input.move * walk_speed() * GUARD_MOVE_SCALE
			else:
				if input.squared or square_ticks > 0:
					_square_up()
				else:
					_turn_to_walk()
				_build_run()
				control = input.move * walk_speed() * run_scale()
	if not guarding:
		guard_rest = 0 if was_guarding else mini(guard_rest + 1, PERFECT_REST)
	_regen_breath()
	_integrate(control)


## Whether what the player wants next may cut the move in progress short now:
## how long to stay square to the aim after it, or -1 for not yet.
func _cut_short() -> int:
	if _buffer_ticks <= 0 and input.is_down(InputRecord.LIGHT) and current_slot == Sim.SLOT_LIGHT \
			and current.leads_to(Sim.SLOT_LIGHT) and current.t >= current.opens_at(Sim.SLOT_LIGHT):
		# Keeping the button down carries a string through to its last blow.
		_buffer_slot = Sim.SLOT_LIGHT
		_buffer_ticks = 1
	if _buffer_ticks > 0:
		return SQUARE_TICKS if current.t >= current.opens_at(_buffer_slot) and _ready_for(_buffer_slot) else -1
	if input.is_down(InputRecord.GUARD):
		return SQUARE_TICKS if current.t >= current.opens_at(Sim.SLOT_GUARD) and breath > 0.0 else -1
	if input.move.length() > 0.5 and current_slot != Sim.SLOT_MOBILITY and current.t >= current.opens_at(Links.WALK):
		return WALKED_OFF_TICKS
	return -1


## Whether a move could begin if they were free. Says nothing and costs
## nothing, unlike try_start().
func _ready_for(move_slot: StringName) -> bool:
	if not moves.has(move_slot) or cooldowns.get(move_slot, 0) > 0:
		return false
	var b: MoveBehaviour = moves[move_slot]
	return (b != current or move_slot == Sim.SLOT_LIGHT) and b.can_start() \
		and breath >= _breath_for(b) and focus >= b.data.focus_cost


func _breath_for(b: MoveBehaviour) -> float:
	return b.breath_cost() * (world.ground.breath_scale(self) if world != null else 1.0)


## Up again, out of reach for a moment if they were off their feet.
func _recover() -> void:
	status = Status.FREE
	thrown_by = -1
	combo = 0
	if fallen:
		fallen = false
		invulnerable_ticks = GETUP_TICKS


## Whoever presses the dodge as they come down rolls up into it, instead of
## lying there until the daze is over.
func _roll_up() -> bool:
	if _buffer_ticks <= 0 or _buffer_slot != Sim.SLOT_MOBILITY or not _ready_for(Sim.SLOT_MOBILITY):
		return false
	stun_ticks = 0
	_recover()
	knock = Vector2.ZERO
	_start_buffered()
	world.fire_cue(&"tech", pos, element.id if element != null else &"", {"slot": slot, "facing": facing})
	return true


func _build_run() -> void:
	var push: float = input.move.length()
	if is_running() and push > 0.5 and input.move.dot(glide) < -0.3 * push * glide.length():
		# Turning about at a run costs the run.
		run_ticks = 0
		world.fire_cue(&"skid", pos, element.id if element != null else &"", {"slot": slot, "facing": glide.normalized()})
	if push > 0.8 and (not input.squared or input.move.dot(facing) > 0.4 * push):
		run_ticks = mini(run_ticks + 1, RUN_UP)
	else:
		run_ticks = maxi(run_ticks - 4, 0)


## True while a blow from the front would be met by a perfect guard.
func guard_is_perfect() -> bool:
	return guarding and guard_ticks <= PERFECT_TICKS and guard_rest >= PERFECT_REST


func try_start(move_slot: StringName) -> bool:
	if status != Status.FREE or not moves.has(move_slot):
		return false
	if cooldowns.get(move_slot, 0) > 0:
		return false
	var b: MoveBehaviour = moves[move_slot]
	# A move looks for its rock, its target and its room where the player
	# aims. If it cannot start after all, nobody turned.
	var was_facing: Vector2 = facing
	if move_slot != Sim.SLOT_MOBILITY:
		_square_up()
	elif not input.squared and input.move.length_squared() > 0.04:
		facing = input.move.normalized()
	if not _can_pay(b):
		facing = was_facing
		return false
	var cost: float = _breath_for(b)
	if cost > 0.0:
		breath -= cost
		_breath_delay = BREATH_DELAY
	focus -= b.data.focus_cost
	status = Status.MOVE
	current = b
	current_slot = move_slot
	# Whatever pace they come in with is what a planted move skids to a stop
	# from; a dash is not a run-up.
	glide = glide.limit_length(walk_speed() * run_scale())
	landed = false
	clean = false
	round_ticks = 0
	if move_slot == Sim.SLOT_LIGHT:
		string_step = (string_step + 1) % b.blows() if string_ticks > 0 else 0
	else:
		string_step = 0
	b.begin(input)
	if is_running() and move_slot != Sim.SLOT_MOBILITY and b.move_scale() < RUN_KEPT:
		world.fire_cue(&"skid", pos, element.id if element != null else &"", {"slot": slot, "facing": glide.normalized()})
	in_stride = is_running() and move_slot != Sim.SLOT_MOBILITY and b.move_scale() >= RUN_KEPT
	if move_slot != Sim.SLOT_MOBILITY and (b.move_scale() < RUN_KEPT or input.move.dot(facing) < -0.3):
		run_ticks = 0
	if move_slot != Sim.SLOT_MOBILITY:
		invulnerable_ticks = 0
		shown_ticks = Ground.RULES.steam_shown_ticks
	if world != null:
		world.emit_event(CombatEvent.Type.MOVE_STARTED, slot, -1, 0.0, pos, b.data.id,
			element.id if element != null else &"")
	return true


func _can_pay(b: MoveBehaviour) -> bool:
	if not b.can_start():
		return false
	if breath < _breath_for(b):
		_say_no(&"no_breath")
		return false
	if focus < b.data.focus_cost:
		_say_no(&"no_focus")
		return false
	return true


## Once for each press. The press itself is tried again on every tick while it is kept.
func _say_no(why: StringName) -> void:
	if world != null and not _said_no:
		world.fire_cue(why, chest(), element.id if element != null else &"", {"slot": slot})
	_said_no = _buffer_ticks > 0


func receive_hit(hit: HitInfo) -> HitInfo.Result:
	if status == Status.KO or (world != null and world.decided):
		return HitInfo.Result.IGNORED
	if is_untouchable():
		slip_past(hit.source)
		return HitInfo.Result.IGNORED
	var result: HitInfo.Result = HitInfo.Result.HIT
	var dmg: float = hit.damage
	var from_front: bool = hit.direction == Vector2.ZERO or facing.dot(-hit.direction) > 0.0
	if from_front and not hit.breaks_guard and not hit.answer and guard_is_perfect():
		return _guard_perfectly(hit)
	if guarding and from_front:
		if hit.breaks_guard:
			result = HitInfo.Result.GUARD_BROKEN
		else:
			var blocked: float = dmg * (moves[Sim.SLOT_GUARD].takes_off(hit) if moves.has(Sim.SLOT_GUARD) else GUARD_REDUCTION)
			dmg -= blocked
			breath -= blocked * GUARD_BREATH_PER_BLOCKED
			_breath_delay = BREATH_DELAY
			if breath <= 0.0:
				breath = 0.0
				result = HitInfo.Result.GUARD_BROKEN
			else:
				result = HitInfo.Result.GUARDED
	var airborne: bool = fallen and not is_grounded()
	var stands: bool = result == HitInfo.Result.HIT and _stands_through(hit)
	if result != HitInfo.Result.GUARDED and not stands:
		if status != Status.HITSTUN:
			combo = 1
		elif hit.use < 0 or hit.use != combo_use:
			combo += 1
		combo_use = hit.use
		dmg *= maxf(COMBO_LEAST, 1.0 - COMBO_LESS * maxi(0, combo - COMBO_FREE))
	health = maxf(0.0, health - dmg)
	focus = minf(MAX_FOCUS, focus + dmg * FOCUS_PER_TAKEN)
	blow_dir = hit.direction
	blow_power = dmg
	last_hit_tick = world.tick if world != null else 0
	last_hit_element = hit.element_id
	shown_ticks = Ground.RULES.steam_shown_ticks
	var attacker: Fighter = world.fighter_in_slot(hit.source) if world != null else null
	if attacker != null and attacker != self:
		attacker.focus = minf(MAX_FOCUS, attacker.focus + dmg * FOCUS_PER_DEALT)
		if attacker.current != null and attacker.current.data.id == hit.move_id:
			attacker.landed = true
			attacker.clean = attacker.clean or result != HitInfo.Result.GUARDED

	add_hit_pause(hit.hit_pause)
	if result == HitInfo.Result.GUARDED:
		knock = hit.direction * hit.knockback * GUARD_PUSH_SCALE
		if moves.has(Sim.SLOT_GUARD):
			moves[Sim.SLOT_GUARD].on_guard(hit)
	elif stands:
		world.fire_cue(&"shrugged", hit.position, element.id, {"slot": slot})
	else:
		_interrupt()
		guarding = false
		status = Status.HITSTUN
		stun_ticks = hit.hitstun
		if result == HitInfo.Result.GUARD_BROKEN:
			stun_ticks += GUARD_BREAK_STUN
		knock = hit.direction * hit.knockback
		thrown_by = hit.source
		if hit.lift > 0.0:
			vel.y = hit.lift
			fallen = true
		elif airborne:
			vel.y = maxf(vel.y, JUGGLE_POP - JUGGLE_LESS * combo)

	if world != null:
		var type: CombatEvent.Type = CombatEvent.Type.HIT
		if result == HitInfo.Result.GUARDED:
			type = CombatEvent.Type.GUARD
		elif result == HitInfo.Result.GUARD_BROKEN:
			type = CombatEvent.Type.GUARD_BREAK
		world.emit_event(type, hit.source, slot, dmg, hit.position, hit.move_id, hit.element_id)
	hit_received.emit(hit, result)
	if health <= 0.0:
		_knock_out(hit)
	return result


## Whether they take this blow on a planted move without being put off it.
func _stands_through(hit: HitInfo) -> bool:
	return status == Status.MOVE and current != null and current.phase() < 2 and not hit.breaks_guard and not hit.answer \
		and hit.lift <= 0.0 and hit.damage <= current.data.stands and health > hit.damage


## A blow by `source` went through the space they are dodging out of.
func slip_past(source: int) -> void:
	if not is_slipping() or landed:
		return
	landed = true
	breath = minf(MAX_BREATH, breath + SLIP_BREATH)
	focus = minf(MAX_FOCUS, focus + SLIP_FOCUS)
	world.fire_cue(&"near_miss", chest(), element.id if element != null else &"", {"slot": slot, "source": source})


func _guard_perfectly(hit: HitInfo) -> HitInfo.Result:
	met_tick = world.tick if world != null else 0
	shown_ticks = Ground.RULES.steam_shown_ticks
	add_hit_pause(hit.hit_pause)
	if world != null:
		world.emit_event(CombatEvent.Type.PERFECT_GUARD, hit.source, slot, 0.0, hit.position,
			hit.move_id, hit.element_id)
	hit_received.emit(hit, HitInfo.Result.PERFECT)
	if moves.has(Sim.SLOT_GUARD):
		moves[Sim.SLOT_GUARD].on_perfect_guard(hit)
	return HitInfo.Result.PERFECT


## Burning ground. It hurts without staggering, so standing in it is a price
## and not a trap.
func burn(amount: float, source_slot: int) -> void:
	if status == Status.KO or amount <= 0.0 or world.decided:
		return
	health = maxf(0.0, health - amount)
	world.fire_cue(&"burned", pos, &"fire", {"slot": slot})
	if health <= 0.0:
		var hit := HitInfo.new()
		hit.source = source_slot
		hit.move_id = &"burning_ground"
		hit.element_id = &"fire"
		_knock_out(hit)


## Put the fighter back on their mark for a new round.
func reset_for_round(spawn: Vector2, face: Vector2) -> void:
	_interrupt()
	pos = Vector3(spawn.x, 0.0, spawn.y)
	vel = Vector3.ZERO
	knock = Vector2.ZERO
	glide = Vector2.ZERO
	facing = face.normalized() if face.length_squared() > 0.0001 else Vector2(0, -1)
	health = max_health
	breath = MAX_BREATH
	status = Status.FREE
	guarding = false
	guard_ticks = 0
	guard_rest = PERFECT_REST
	fallen = false
	thrown_by = -1
	run_ticks = 0
	square_ticks = 0
	in_stride = false
	landed = false
	clean = false
	slow_ticks = 0
	round_ticks = 0
	round_slot = -1
	string_step = 0
	string_ticks = 0
	combo = 0
	combo_use = -1
	stun_ticks = 0
	hit_pause = 0
	invulnerable_ticks = 0
	shown_ticks = 0
	_prev_buttons = 0
	_buffer_ticks = 0
	_breath_delay = 0
	input = InputRecord.new()
	met_tick = -1000
	last_hit_tick = -1000
	for s: StringName in cooldowns:
		cooldowns[s] = 0
	for b: MoveBehaviour in moves.values():
		b.reset()
	if input_source != null:
		input_source.reset()
	sync_node(false)
	reset_physics_interpolation()


func capture_state() -> FighterState:
	var s := FighterState.new()
	s.slot = slot
	s.position = pos
	s.velocity = vel
	s.knock = knock
	s.glide = glide
	s.facing = facing
	s.health = health
	s.breath = breath
	s.focus = focus
	s.status = status
	s.guarding = guarding
	s.guard_ticks = guard_ticks
	s.guard_rest = guard_rest
	s.fallen = fallen
	s.thrown_by = thrown_by
	s.run_ticks = run_ticks
	s.square_ticks = square_ticks
	s.landed = landed
	s.clean = clean
	s.slow_ticks = slow_ticks
	s.round_slot = round_slot
	s.round_ticks = round_ticks
	s.round_count = round_count
	s.round_turn = round_turn
	s.round_far = round_far
	s.in_stride = in_stride
	s.string_step = string_step
	s.string_ticks = string_ticks
	s.combo = combo
	s.combo_use = combo_use
	s.invulnerable_ticks = invulnerable_ticks
	s.move_slot = Sim.slot_index(current_slot) if current != null else -1
	s.move_tick = current.t if current != null else 0
	s.stun_ticks = stun_ticks
	s.hit_pause = hit_pause
	s.shown_ticks = shown_ticks
	return s


## Copy the node transform from the simulation state. The drawn body swings
## round to where the rules already have it facing.
func sync_node(swing: bool = true) -> void:
	position = pos
	var way: float = atan2(-facing.x, -facing.y)
	rotation.y = rotate_toward(rotation.y, way, deg_to_rad(DRAWN_TURN)) if swing else way


func _default_behaviour(move_slot: StringName) -> Script:
	match move_slot:
		Sim.SLOT_LIGHT, Sim.SLOT_HEAVY, Sim.SLOT_SIGNATURE:
			return StrikeMove
		Sim.SLOT_RANGED:
			return ProjectileMove
		Sim.SLOT_MOBILITY:
			return DashMove
	return null


func add_hit_pause(ticks: int) -> void:
	if ticks > hit_pause:
		hit_pause = ticks
		_pause_tick = world.tick if world != null else -1


func _note_presses(pressed: int, count_down: bool = true) -> void:
	# Once the blow has gone out a press is about what comes after it.
	var kept: bool = status == Status.MOVE and current.phase() > 0
	if count_down and _buffer_ticks > 0 and not kept:
		_buffer_ticks -= 1
	for s: StringName in Sim.SLOTS:
		if s != Sim.SLOT_GUARD and (pressed & InputRecord.button_for_slot(s)) != 0:
			_buffer_slot = s
			_buffer_ticks = BUFFER_TICKS
			_said_no = false


## The move in progress has used the last press itself.
func spend_press() -> void:
	_buffer_ticks = 0


func _start_buffered() -> bool:
	if _buffer_ticks <= 0:
		return false
	if try_start(_buffer_slot):
		_buffer_ticks = 0
		return true
	return false


## Face the aim, now. Without one, the way the stick is pushed.
func _square_up() -> void:
	if input.aim.length_squared() > 0.0001:
		facing = input.aim.normalized()
	elif input.move.length_squared() > 0.04:
		facing = input.move.normalized()


## Come round to the way they are walking.
func _turn_to_walk() -> void:
	if input.move.length_squared() <= 0.04:
		return
	var left: float = facing.angle_to(input.move)
	var most: float = deg_to_rad(clampf(rad_to_deg(absf(left)) * TURN_SHARE, TURN_LEAST, TURN_MOST))
	facing = input.move.normalized() if absf(left) <= most else facing.rotated(signf(left) * most).normalized()


func _end_move(square: int = SQUARE_TICKS) -> void:
	if current != null:
		if current_slot == Sim.SLOT_MOBILITY:
			run_ticks = RUN_UP
		else:
			square_ticks = square
		if current_slot == Sim.SLOT_LIGHT:
			string_ticks = current.total_ticks() - current.t + STRING_TICKS
		cooldowns[current_slot] = current.data.cooldown
		current.finish()
	current = null
	current_slot = &""
	in_stride = false
	if status == Status.MOVE:
		status = Status.FREE


func _interrupt() -> void:
	round_ticks = 0
	if current != null:
		current.on_interrupt()
		_end_move()
	string_ticks = 0


func _regen_breath() -> void:
	if _breath_delay > 0:
		_breath_delay -= 1
	elif status != Status.KO:
		breath = minf(MAX_BREATH, breath + BREATH_REGEN)


func _integrate(control: Vector2) -> void:
	var k: float = knock.length()
	if k > 0.0:
		knock = knock * (maxf(0.0, k - KNOCK_DECEL * Sim.DT) / k)
	var horizontal: Vector2 = knock
	if (status == Status.FREE or status == Status.MOVE) and round_ticks > 0:
		horizontal = _carried_round()
		glide = horizontal.limit_length(walk_speed() * RUN_SCALE)
	elif status == Status.FREE or status == Status.MOVE:
		horizontal += _footing(control)
	else:
		glide = Vector2.ZERO
	# Held up by a move, they are over the floor but not over the stones.
	var held_at: float = current.height() if status == Status.MOVE and current != null else -1.0
	if held_at >= 0.0:
		vel.y = (held_at - pos.y) / Sim.DT
		pos.y = held_at
	elif pos.y > 0.0 or vel.y > 0.0:
		vel.y -= GRAVITY * Sim.DT
		pos.y += vel.y * Sim.DT
		if pos.y <= 0.0:
			if fallen:
				world.fire_cue(&"land", Vector3(pos.x, 0, pos.z), last_hit_element, {"slot": slot, "speed": -vel.y})
				if status == Status.HITSTUN and -vel.y >= HARD_LANDING:
					stun_ticks = maxi(stun_ticks, FLOORED)
					invulnerable_ticks = maxi(invulnerable_ticks, stun_ticks)
			pos.y = 0.0
			vel.y = 0.0
	vel.x = horizontal.x
	vel.z = horizontal.y
	var p: Vector2 = pos2() + horizontal * Sim.DT
	if world != null:
		var way: Vector2 = horizontal * Sim.DT
		p = world.collision.move_circle(pos2(), way, RADIUS, 0.0 if held_at >= 0.0 else pos.y, _passable())
		if status == Status.HITSTUN and k >= SLAM_SPEED \
				and (p - pos2()).dot(way) < way.length_squared() * 0.5:
			set_pos2(p)
			_slam(knock.normalized())
			return
		if k <= 0.0 and status != Status.HITSTUN and p.distance_squared_to(pos2() + way) > 0.000001:
			_held_up((p - pos2()) / Sim.DT)
	set_pos2(p)


## Up against stone they are as fast as they get on, not as fast as they push,
## or the legs go on running and stride into the wall.
func _held_up(speed: Vector2) -> void:
	vel.x = speed.x
	vel.z = speed.y
	if round_ticks <= 0:
		glide = speed.limit_length(glide.length())
	if speed.length() < walk_speed() * 0.6:
		run_ticks = 0


## Thrown into something that does not give way.
func _slam(way: Vector2) -> void:
	var stone: CollisionWorld.Obstacle = world.collision.obstacle_at(pos2() + way * 0.2, RADIUS, pos.y)
	var by: int = thrown_by
	knock = -way * SLAM_SPEED * 0.45
	vel.y = maxf(vel.y, 3.0)
	fallen = true
	stun_ticks += SLAM_STUN
	health = maxf(0.0, health - SLAM_DAMAGE)
	last_hit_tick = world.tick
	var against: Vector3 = chest() + Vector3(way.x, 0, way.y) * RADIUS
	world.emit_event(CombatEvent.Type.HIT, by, slot, SLAM_DAMAGE, against, &"slam", last_hit_element)
	world.fire_cue(&"slam", against, last_hit_element, {"slot": slot})
	if stone != null and stone.owner is Cover:
		(stone.owner as Cover).take_damage(SLAM_STONE, by)
	if health <= 0.0:
		var hit := HitInfo.new()
		hit.source = by
		hit.move_id = &"slam"
		_knock_out(hit)


## Stone this fighter goes through right now.
func _passable() -> Array[CollisionWorld.Obstacle]:
	var out: Array[CollisionWorld.Obstacle] = []
	if status == Status.MOVE and current != null and current.passes_stone():
		for c: Cover in world.covers():
			if c.kind == Cover.Kind.RAISED or c.kind == Cover.Kind.LOW_WALL:
				out.append(c.obstacle)
	return out


## How much faster than it averages it is early on, and the furthest it takes
## them nearer or further off in a tick, metres.
const ROUND_BURST: float = 0.5
const ROUND_PULLS: float = 0.30


## The speed that takes them one tick further round (see go_round). Most of
## it comes early, so it bursts away and settles.
func _carried_round() -> Vector2:
	var about: Fighter = world.fighter_in_slot(round_slot)
	if about == null or about.is_knocked_out():
		round_ticks = 0
		return glide
	var off: Vector2 = pos2() - about.pos2()
	if off.length() < 0.05:
		off = -facing * 0.05
	var share: float = Stride.of_the_rest(round_count - round_ticks, round_count, ROUND_BURST)
	var turn: float = round_turn * share
	# If they have run off meanwhile they are not flown after.
	var away: float = move_toward(off.length(), lerpf(off.length(), round_far, share), ROUND_PULLS)
	var want: Vector2 = about.pos2() + off.normalized().rotated(turn) * away
	round_turn -= turn
	round_ticks -= 1
	if status == Status.MOVE and current.phase() > 0 or status == Status.FREE:
		facing = (about.pos2() - want).normalized()
	return (want - pos2()) / Sim.DT


## The walk this tick. Feet take a moment to reach the speed they are told
## and a shorter one to stop or turn about. On wet ground a fighter who slows
## down slides on: from a full walk, as far as GroundRules.wet_slide.
func _footing(control: Vector2) -> Vector2:
	if status == Status.MOVE and current != null and current.drives():
		glide = control
		return control
	if status == Status.MOVE and control.length_squared() < glide.length_squared():
		glide = glide.limit_length(maxf(walk_speed() * RUN_SCALE, control.length()))
		glide = glide.move_toward(control, SKID * Sim.DT)
		return glide
	# Whatever a dash leaves over is not carried on into the walk.
	glide = glide.limit_length(maxf(walk_speed() * run_scale(), control.length()))
	var slower: bool = control.length_squared() < glide.length_squared()
	var rate: float = SPEED_UP if not slower and control.dot(glide) >= 0.0 else SLOW_DOWN
	if slower and status == Status.FREE and world != null and world.ground.slides(self):
		rate = walk_speed() * walk_speed() / (2.0 * world.ground.rules.wet_slide)
	glide = glide.move_toward(control, rate * Sim.DT)
	return glide


func _knock_out(hit: HitInfo) -> void:
	_interrupt()
	status = Status.KO
	guarding = false
	stun_ticks = 0
	if world != null:
		world.emit_event(CombatEvent.Type.KNOCKOUT, hit.source, slot, 0.0, pos, hit.move_id,
			hit.element_id)
	knocked_out.emit(self)
