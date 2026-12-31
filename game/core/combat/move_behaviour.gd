class_name MoveBehaviour
extends RefCounted
## What a move does, tick by tick. One instance per fighter per slot, built
## from a MoveData file. Subclass this for a move that needs its own logic;
## the generic StrikeMove, ProjectileMove and DashMove cover the common cases
## from data alone.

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


## The tick from which `next` (a slot, or Links.WALK) may cut this move short.
## Each trade joins its moves up in its own way (see Links); a move may still
## have its own say.
func opens_at(next: StringName) -> int:
	return fighter.links.opens_at(self, next)


## Whether `next` can follow before this move is quite over.
func leads_to(next: StringName) -> bool:
	return fighter.links.leads_to(self, next)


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


## Whether they are clear of the floor on this tick of the move, so that what
## lies on it does nothing to them.
func flies() -> bool:
	return false


## How high off the floor the move itself holds the fighter right now, metres,
## or less than nothing for a move that leaves that to their fall.
func height() -> float:
	return -1.0


## How much of a blow an ordinary guard takes off, 0 to 1. Asked of the guard
## slot's behaviour.
func takes_off(_hit: HitInfo) -> float:
	return Fighter.GUARD_REDUCTION


## The fighter raised their guard just before a blow landed (see
## Fighter.PERFECT_TICKS). Called on the guard slot's behaviour.
func on_perfect_guard(_hit: HitInfo) -> void:
	pass


## A blow was blocked by an ordinary guard. Called on the guard slot's
## behaviour, after the blow has been dealt with.
func on_guard(_hit: HitInfo) -> void:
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
