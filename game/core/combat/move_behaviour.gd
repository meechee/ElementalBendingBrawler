class_name MoveBehaviour
extends RefCounted
## What a move does, tick by tick. One instance per fighter per slot, built
## from a MoveData file. Subclass this for a move that needs its own logic;
## the generic StrikeMove, ProjectileMove and DashMove cover the common cases
## from data alone.

var fighter: Fighter
var data: MoveData
## Ticks since the move began.
var t: int = 0
var active: bool = false


func setup(owner: Fighter, move_data: MoveData) -> void:
	fighter = owner
	data = move_data


## Extra conditions beyond cooldown and breath, which the fighter checks.
func can_start() -> bool:
	return true


func breath_cost() -> float:
	return data.breath_cost


func begin(_inp: InputRecord) -> void:
	t = 0
	active = true


## Advance one tick. Return false on the tick the move ends.
func step(_inp: InputRecord, _pressed: int) -> bool:
	t += 1
	on_tick()
	return t < total_ticks()


func on_tick() -> void:
	pass


func total_ticks() -> int:
	return data.total_ticks()


## Horizontal velocity the fighter gets from the player while the move runs.
func control_velocity(inp: InputRecord) -> Vector2:
	return inp.move * fighter.walk_speed() * fighter.run_scale() * move_scale()


## Share of their walking or running pace the fighter keeps during the move.
func move_scale() -> float:
	return data.move_scale


## Whether the fighter may keep turning to the aim direction mid-move.
func tracks_aim() -> bool:
	return false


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
	active = false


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
