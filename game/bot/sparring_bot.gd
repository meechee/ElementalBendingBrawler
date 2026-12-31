class_name SparringBot
extends InputSource
## Placeholder practice opponent, so the foundation is playable alone and so
## soak tests have something to drive six fighters. It presses the same six
## buttons a player does and sees only the world state. The bot lane replaces
## this with the real thing (scored options, three levels, use of cover).

const THINK_TICKS: int = 10

var rng := RandomNumberGenerator.new()
var _plan: InputRecord = InputRecord.new()
var _strafe: float = 1.0
var _next_think: int = 0
var _tap: int = 0
var _seed: int = 1
## Where an enemy was last seen, for when steam hides them all.
var _last_seen: Vector2 = Vector2.ZERO


func _init(seed_value: int = 1) -> void:
	_seed = seed_value
	rng.seed = seed_value


func reset() -> void:
	rng.seed = _seed
	_plan = InputRecord.new()
	_next_think = 0
	_tap = 0
	_last_seen = Vector2.ZERO


func sample(fighter: Fighter, world: SimWorld) -> InputRecord:
	var out: InputRecord = _plan.copy()
	# Buttons are tapped for one tick, then released, like a thumb.
	out.buttons = (_plan.buttons & InputRecord.GUARD) | _tap
	_tap = 0
	if world.tick < _next_think:
		return out
	_next_think = world.tick + THINK_TICKS + rng.randi_range(0, 4)
	_plan = InputRecord.new()
	var target: Fighter = world.nearest_enemy(fighter, true)
	if target == null:
		if world.nearest_enemy(fighter) != null:
			_search(fighter)
			_mind_the_floor(fighter, world, Vector2.ZERO)
		return out
	_last_seen = target.pos2()
	var off: Vector2 = target.pos2() - fighter.pos2()
	var dist: float = off.length()
	var to: Vector2 = off / dist if dist > 0.01 else fighter.facing
	var clear: bool = world.collision.segment_clear(fighter.pos2(), target.pos2(), Fighter.CHEST)
	_plan.aim = to
	if rng.randf() < 0.15:
		_strafe = -_strafe
	var side: Vector2 = to.orthogonal() * _strafe
	# Each trade's light attack reaches a different distance: a ribbon of
	# water goes further than a puff of air. Close in to that distance.
	var close: float = _reach(fighter, Sim.SLOT_LIGHT) + Fighter.RADIUS - 0.1
	if dist > 9.0 or not clear:
		_plan.move = (to + side * (0.9 if not clear else 0.3)).normalized()
	elif dist > close - 0.1:
		_plan.move = (to * 0.6 + side * 0.8).normalized()
	else:
		_plan.move = side * 0.5

	_mind_the_floor(fighter, world, off)

	var roll: float = rng.randf()
	if clear and dist < close:
		if roll < 0.55:
			_tap = InputRecord.LIGHT
		elif roll < 0.7 and fighter.breath > 40.0 and dist < _reach(fighter, Sim.SLOT_HEAVY) + Fighter.RADIUS:
			_tap = InputRecord.HEAVY
		elif roll < 0.85:
			_plan.buttons = InputRecord.GUARD
	elif clear and roll < 0.3 and fighter.breath > 40.0 \
			and dist < _reach(fighter, Sim.SLOT_HEAVY) + Fighter.RADIUS:
		# Some heavies reach well past the light: a wave runs six metres.
		_tap = InputRecord.HEAVY
	elif clear and dist < 20.0 and _special_is_free(fighter):
		# A rock already up costs nothing to send. Do not stand about.
		_tap = InputRecord.RANGED
	elif clear and dist < 20.0 and fighter.breath > 30.0:
		if roll < 0.5:
			_tap = InputRecord.RANGED
		elif roll < 0.58 and fighter.breath > 60.0:
			_tap = InputRecord.MOBILITY
	elif roll < 0.1 and fighter.breath > 70.0:
		_tap = InputRecord.MOBILITY
	return out


## Someone is out there in the steam. Walk to where an enemy was last seen,
## then circle, guard up now and then. Never aims at the hidden fighter: the
## bot knows no more than a player would.
func _search(fighter: Fighter) -> void:
	var off: Vector2 = _last_seen - fighter.pos2()
	var to: Vector2 = off.normalized() if off.length() > 0.5 else fighter.facing
	_plan.aim = to
	if off.length() > 3.0:
		_plan.move = to
	else:
		_plan.move = to.orthogonal() * _strafe * 0.6
		if rng.randf() < 0.3:
			_plan.buttons = InputRecord.GUARD


## Read the marks on the floor as a player does: get out of fire, slip into
## steam when badly hurt, and as a Tidewright fight from wet ground.
## `enemy_off` is the way to the target.
func _mind_the_floor(fighter: Fighter, world: SimWorld, enemy_off: Vector2) -> void:
	var fire: Ground.Mark = world.ground.fire_under(fighter)
	if fire == null and _plan.move != Vector2.ZERO:
		# About to walk into one: go round it.
		for m: Ground.Mark in world.ground.of_kind(Ground.Kind.FIRE):
			if world.can_hit(m.owner, fighter) and m.holds(fighter.pos2() + _plan.move * 1.5, 0.3):
				var out: Vector2 = fighter.pos2() - m.at
				var round_it: Vector2 = out.orthogonal().normalized()
				if round_it.dot(_plan.move) < 0.0:
					round_it = -round_it
				_plan.move = (round_it + out.normalized() * 0.4).normalized()
				return
	if fire != null:
		var away: Vector2 = fighter.pos2() - fire.at
		_plan.move = away.normalized() if away.length() > 0.05 else fighter.facing.orthogonal()
		_plan.buttons = 0
		return
	if fighter.health < Fighter.MAX_HEALTH * 0.35 and enemy_off.length() > 4.0:
		for m: Ground.Mark in world.ground.of_kind(Ground.Kind.STEAM):
			var to: Vector2 = m.at - fighter.pos2()
			if to.length() < 7.0 and to.length() > 0.8:
				_plan.move = to.normalized()
				return
	if fighter.element != null and fighter.element.id == world.ground.rules.wet_trade \
			and world.ground.mark_under(fighter.pos2(), Ground.Kind.WET) == null:
		for m: Ground.Mark in world.ground.of_kind(Ground.Kind.WET):
			var to: Vector2 = m.at - fighter.pos2()
			if to.length() < 5.0:
				_plan.move = (_plan.move * 0.5 + to.normalized()).normalized()
				return


static func _special_is_free(fighter: Fighter) -> bool:
	var b: MoveBehaviour = fighter.moves.get(Sim.SLOT_RANGED)
	return b != null and b.breath_cost() <= 0.0


static func _reach(fighter: Fighter, move_slot: StringName) -> float:
	var b: MoveBehaviour = fighter.moves.get(move_slot)
	return b.data.reach if b != null else 2.0
