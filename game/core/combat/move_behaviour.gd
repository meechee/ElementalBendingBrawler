class_name MoveBehaviour
extends RefCounted
## What a move does, tick by tick. One instance per fighter per slot, built
## from a MoveData file. Subclass this for a move that needs its own logic;
## the generic StrikeMove, ProjectileMove and DashMove cover the common cases
## from data alone.

## Walking off out of a move, as a thing to do next (see opens_at).
const WALK: StringName = &"walk"
## How much of a move's recovery has to be served before something else may
## cut in, when the move hit nobody. A blow that landed opens far sooner.
const DODGE_AFTER: float = 0.35
const LINK_AFTER: float = 0.6
const GUARD_AFTER: float = 0.6
const WALK_AFTER: float = 0.5
## Ticks of recovery every link takes, so that each blow is still seen.
const LINK_LEAST: int = 3

var fighter: Fighter
## The numbers in use: those of the blow of the string being struck, and
## between moves the first blow's.
var data: MoveData
## Ticks since the move began.
var t: int = 0
var active: bool = false
var _blows: Array[MoveData] = []


func setup(owner: Fighter, move_data: MoveData) -> void:
	fighter = owner
	data = move_data
	_blows = [move_data]
	for changes: Dictionary in move_data.string:
		_blows.append(move_data.changed(changes))


## How many blows its string has. 1 for a move that has none.
func blows() -> int:
	return _blows.size()


## Extra conditions beyond cooldown and breath, which the fighter checks.
func can_start() -> bool:
	return true


func breath_cost() -> float:
	return data.breath_cost


func begin(_inp: InputRecord) -> void:
	t = 0
	active = true
	data = _blows[fighter.string_step % _blows.size()] if data.slot == Sim.SLOT_LIGHT else _blows[0]


## The move is over, however it ended.
func finish() -> void:
	active = false
	data = _blows[0]


## Advance one tick. Return false on the tick the move ends.
func step(_inp: InputRecord, _pressed: int) -> bool:
	t += 1
	on_tick()
	return t < total_ticks()


func on_tick() -> void:
	pass


func total_ticks() -> int:
	return data.total_ticks()


## The tick its recovery begins.
func settles_at() -> int:
	return data.startup + data.active


## The tick from which `next` (a slot, or WALK) may cut this move short.
## A light leads into another light until its string is done, and into
## anything bigger; a heavy into a special. A dodge gets out of anything that
## landed, and out of most of a miss. Never before its own blow is struck.
func opens_at(next: StringName) -> int:
	var whole: int = total_ticks()
	if data.slot == Sim.SLOT_SIGNATURE:
		return whole
	var from: int = settles_at()
	var rest: int = whole - from
	match next:
		WALK:
			return from + ceili(rest * WALK_AFTER)
		Sim.SLOT_GUARD:
			return from + ceili(rest * GUARD_AFTER)
		Sim.SLOT_MOBILITY:
			return data.startup if fighter.landed else from + ceili(rest * DODGE_AFTER)
	if not leads_to(next):
		return whole
	return from + (mini(LINK_LEAST, rest) if fighter.landed else ceili(rest * LINK_AFTER))


## Whether `next` can follow before this move is quite over.
func leads_to(next: StringName) -> bool:
	if data.slot == Sim.SLOT_LIGHT and next == Sim.SLOT_LIGHT:
		return fighter.string_step + 1 < _blows.size()
	return data.slot != Sim.SLOT_MOBILITY and Sim.STRENGTH.find(next) > Sim.STRENGTH.find(data.slot)


## Horizontal velocity the fighter gets from the player while the move runs.
func control_velocity(inp: InputRecord) -> Vector2:
	return inp.move * fighter.walk_speed() * fighter.run_scale() * move_scale()


## Share of their walking or running pace the fighter keeps during the move.
func move_scale() -> float:
	return data.move_scale


## Whether the fighter may keep turning to the aim direction mid-move.
func tracks_aim() -> bool:
	return false


## Whether the move carries the fighter along by itself right now, at the
## speed it asks for, instead of through their feet.
func drives() -> bool:
	return false


## Whether nothing can hit the fighter on this tick of the move.
func slips() -> bool:
	return t >= data.slips.x and t < data.slips.y


## Whether the fighter goes through low walls and raised stone while the move
## runs, instead of being stopped by them.
func passes_stone() -> bool:
	return false


## The fighter raised their guard just before a blow landed (see
## Fighter.PERFECT_TICKS). Called on the guard slot's behaviour.
func on_perfect_guard(_hit: HitInfo) -> void:
	pass


## A hit, guard break or knockout cut the move short.
func on_interrupt() -> void:
	pass


## Runs every tick the move is not the active one. For things a move leaves
## behind, such as a raised rock.
func idle_step() -> void:
	pass


## A new round is starting.
func reset() -> void:
	t = 0
	finish()


## Which pose family the rig should show, and how far through it we are.
func pose() -> StringName:
	return data.pose


## 0 gather, 1 strike, 2 settle.
func phase() -> int:
	if t < data.startup:
		return 0
	if t < data.startup + data.active:
		return 1
	return 2
