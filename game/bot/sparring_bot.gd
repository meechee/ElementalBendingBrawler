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


func _init(seed_value: int = 1) -> void:
	_seed = seed_value
	rng.seed = seed_value


func reset() -> void:
	rng.seed = _seed
	_plan = InputRecord.new()
	_next_think = 0
	_tap = 0


func sample(fighter: Fighter, world: SimWorld) -> InputRecord:
	var out: InputRecord = _plan.copy()
	# Buttons are tapped for one tick, then released, like a thumb.
	out.buttons = (_plan.buttons & InputRecord.GUARD) | _tap
	_tap = 0
	if world.tick < _next_think:
		return out
	_next_think = world.tick + THINK_TICKS + rng.randi_range(0, 4)
	_plan = InputRecord.new()
	var target: Fighter = world.nearest_enemy(fighter)
	if target == null:
		return out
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

	var roll: float = rng.randf()
	if clear and dist < close:
		if roll < 0.55:
			_tap = InputRecord.LIGHT
		elif roll < 0.7 and fighter.breath > 40.0 and dist < _reach(fighter, Sim.SLOT_HEAVY) + Fighter.RADIUS:
			_tap = InputRecord.HEAVY
		elif roll < 0.85:
			_plan.buttons = InputRecord.GUARD
	elif clear and dist < 20.0 and fighter.breath > 30.0:
		if roll < 0.5:
			_tap = InputRecord.RANGED
		elif roll < 0.58 and fighter.breath > 60.0:
			_tap = InputRecord.MOBILITY
	elif roll < 0.1 and fighter.breath > 70.0:
		_tap = InputRecord.MOBILITY
	return out


static func _reach(fighter: Fighter, move_slot: StringName) -> float:
	var b: MoveBehaviour = fighter.moves.get(move_slot)
	return b.data.reach if b != null else 2.0
