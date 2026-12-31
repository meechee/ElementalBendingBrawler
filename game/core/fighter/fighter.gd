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
const BUFFER_TICKS: int = 8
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
## Ticks nothing can hit a fighter who was launched and is getting up. It
## ends early if they attack.
const GETUP_TICKS: int = 20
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
## The attack in progress has hit someone: a dash may cut it short.
var landed: bool = false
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
var last_hit_element: StringName = &""

var _prev_buttons: int = 0
var _buffer_slot: StringName = &""
var _buffer_ticks: int = 0
var _breath_delay: int = 0
var _pause_tick: int = -1


func set_element(def: ElementDef) -> void:
	element = def
	moves.clear()
	cooldowns.clear()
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


func walk_speed() -> float:
	return WALK_SPEED * (element.walk_speed_scale if element != null else 1.0) \
		* (world.ground.walk_scale(self) if world != null else 1.0)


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
	for s: StringName in cooldowns:
		if cooldowns[s] > 0:
			cooldowns[s] -= 1
	_note_presses(pressed)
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
			if stun_ticks <= 0 and (not fallen or is_grounded()):
				status = Status.FREE
				thrown_by = -1
				if fallen:
					fallen = false
					invulnerable_ticks = GETUP_TICKS
		Status.MOVE:
			if current.tracks_aim():
				_square_up()
			var still: bool = current.step(input, pressed)
			control = current.control_velocity(input)
			if not still:
				_end_move()
			elif landed and _buffer_slot == Sim.SLOT_MOBILITY and _buffer_ticks > 0 and current_slot != Sim.SLOT_MOBILITY:
				# A blow that landed can be followed at once.
				_end_move()
				if _start_buffered():
					control = Vector2.ZERO
		Status.FREE:
			square_ticks = maxi(square_ticks - 1, 0)
			if input.is_down(InputRecord.GUARD) and breath > 0.0 and is_grounded():
				guarding = true
				_square_up()
				if not was_guarding:
					guard_ticks = 0
				guard_ticks = mini(guard_ticks + 1, 250)
				breath = maxf(0.0, breath - GUARD_HOLD_DRAIN)
				_breath_delay = BREATH_DELAY
				run_ticks = 0
				control = input.move * walk_speed() * GUARD_MOVE_SCALE
			elif not _start_buffered():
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


func _build_run() -> void:
	var push: float = input.move.length()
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
	var cost: float = b.breath_cost() * (world.ground.breath_scale(self) if world != null else 1.0)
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
	b.begin(input)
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
	var cost: float = b.breath_cost() * (world.ground.breath_scale(self) if world != null else 1.0)
	if breath < cost:
		if world != null:
			world.fire_cue(&"no_breath", chest(), element.id if element != null else &"", {"slot": slot})
		return false
	if focus < b.data.focus_cost:
		if world != null:
			world.fire_cue(&"no_focus", chest(), element.id if element != null else &"", {"slot": slot})
		return false
	return true


func receive_hit(hit: HitInfo) -> HitInfo.Result:
	if status == Status.KO or invulnerable_ticks > 0:
		return HitInfo.Result.IGNORED
	var result: HitInfo.Result = HitInfo.Result.HIT
	var dmg: float = hit.damage
	var from_front: bool = hit.direction == Vector2.ZERO or facing.dot(-hit.direction) > 0.0
	if from_front and not hit.breaks_guard and guard_is_perfect():
		return _guard_perfectly(hit)
	if guarding and from_front:
		if hit.breaks_guard:
			result = HitInfo.Result.GUARD_BROKEN
		else:
			var blocked: float = dmg * GUARD_REDUCTION
			dmg -= blocked
			breath -= blocked * GUARD_BREATH_PER_BLOCKED
			_breath_delay = BREATH_DELAY
			if breath <= 0.0:
				breath = 0.0
				result = HitInfo.Result.GUARD_BROKEN
			else:
				result = HitInfo.Result.GUARDED
	health = maxf(0.0, health - dmg)
	focus = minf(MAX_FOCUS, focus + dmg * FOCUS_PER_TAKEN)
	last_hit_tick = world.tick if world != null else 0
	last_hit_element = hit.element_id
	shown_ticks = Ground.RULES.steam_shown_ticks
	var attacker: Fighter = world.fighter_in_slot(hit.source) if world != null else null
	if attacker != null and attacker != self:
		attacker.focus = minf(MAX_FOCUS, attacker.focus + dmg * FOCUS_PER_DEALT)
		if attacker.current != null and attacker.current.data.id == hit.move_id:
			attacker.landed = true

	add_hit_pause(hit.hit_pause)
	if result == HitInfo.Result.GUARDED:
		knock = hit.direction * hit.knockback * GUARD_PUSH_SCALE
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


func _guard_perfectly(hit: HitInfo) -> HitInfo.Result:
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
	if status == Status.KO or amount <= 0.0:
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
	stun_ticks = 0
	hit_pause = 0
	invulnerable_ticks = 0
	shown_ticks = 0
	_prev_buttons = 0
	_buffer_ticks = 0
	_breath_delay = 0
	input = InputRecord.new()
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
	s.in_stride = in_stride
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
	if count_down and _buffer_ticks > 0:
		_buffer_ticks -= 1
	for s: StringName in Sim.SLOTS:
		if s != Sim.SLOT_GUARD and (pressed & InputRecord.button_for_slot(s)) != 0:
			_buffer_slot = s
			_buffer_ticks = BUFFER_TICKS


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


func _end_move() -> void:
	if current != null:
		if current_slot == Sim.SLOT_MOBILITY:
			run_ticks = RUN_UP
		else:
			square_ticks = SQUARE_TICKS
		cooldowns[current_slot] = current.data.cooldown
		current.active = false
	current = null
	current_slot = &""
	in_stride = false
	if status == Status.MOVE:
		status = Status.FREE


func _interrupt() -> void:
	if current != null:
		current.on_interrupt()
		_end_move()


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
	if status == Status.FREE or status == Status.MOVE:
		horizontal += _footing(control)
	else:
		glide = Vector2.ZERO
	if pos.y > 0.0 or vel.y > 0.0:
		vel.y -= GRAVITY * Sim.DT
		pos.y += vel.y * Sim.DT
		if pos.y <= 0.0:
			pos.y = 0.0
			vel.y = 0.0
	vel.x = horizontal.x
	vel.z = horizontal.y
	var p: Vector2 = pos2() + horizontal * Sim.DT
	if world != null:
		var way: Vector2 = horizontal * Sim.DT
		p = world.collision.move_circle(pos2(), way, RADIUS, pos.y, _passable())
		if status == Status.HITSTUN and k >= SLAM_SPEED \
				and (p - pos2()).dot(way) < way.length_squared() * 0.5:
			set_pos2(p)
			_slam(knock.normalized())
			return
	set_pos2(p)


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


## The walk this tick. Feet take a moment to reach the speed they are told
## and a shorter one to stop or turn about. On wet ground a fighter who slows
## down slides on: from a full walk, as far as GroundRules.wet_slide.
func _footing(control: Vector2) -> Vector2:
	if status == Status.MOVE and current != null and current_slot != Sim.SLOT_MOBILITY \
			and control.length_squared() < glide.length_squared():
		glide = glide.move_toward(control, SKID * Sim.DT)
		return glide
	if status == Status.MOVE and current_slot == Sim.SLOT_MOBILITY:
		glide = control
		return control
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
