class_name SimWorld
extends Node3D
## The whole simulation for one match: fighters, cover, projectiles and the
## collision world. `step()` advances exactly one tick. Nothing in here reads
## the clock, the renderer or the Input singleton, so it runs the same with
## or without graphics, and as fast as the CPU allows in tests.

signal combat_event(event: CombatEvent)
## An effect or sound should play. Effects and audio lanes listen to this;
## the simulation never depends on what they do with it.
signal cue(cue_name: StringName, position: Vector3, element_id: StringName, data: Dictionary)

const MAX_EVENTS: int = 512

var tick: int = 0
var collision := CollisionWorld.new()
var fighters: Array[Fighter] = []
var entities: Array[SimEntity] = []
## Out of the rules, and shown for one tick more (see SimEntity.seen_out).
var _leaving: Array[SimEntity] = []
## Water, fire and steam on the floor.
var ground := Ground.new()
var friendly_fire: bool = false
## The round is won: what is still in the air hurts nobody.
var decided: bool = false
var events: Array[CombatEvent] = []
## When true, every tick's inputs are kept in `input_history` for replays.
var record_inputs: bool = false
var input_history: Array[PackedByteArray] = []
## When true, each tick's state hash is kept in `hash_history`.
var record_hashes: bool = false
var hash_history: PackedInt64Array = PackedInt64Array()


func _init() -> void:
	ground.world = self


func add_fighter(f: Fighter) -> void:
	f.world = self
	fighters.append(f)
	fighters.sort_custom(func(a: Fighter, b: Fighter) -> bool: return a.slot < b.slot)
	if f.get_parent() == null:
		add_child(f)


func fighter_in_slot(slot: int) -> Fighter:
	for f: Fighter in fighters:
		if f.slot == slot:
			return f
	return null


func spawn(e: SimEntity) -> void:
	e.world = self
	entities.append(e)
	if e.get_parent() == null:
		add_child(e)


func step() -> void:
	tick += 1
	var frame := PackedByteArray()
	for f: Fighter in fighters:
		f.gather_input()
		if record_inputs:
			frame.append_array(f.input_bytes)
	if record_inputs:
		input_history.append(frame)
	for f: Fighter in fighters:
		f.sim_step()
	_separate_fighters()
	# Entities may spawn more entities while stepping; those wait a tick.
	for e: SimEntity in entities.duplicate():
		if e.alive:
			e.sim_step()
	_see_out()
	var kept: Array[SimEntity] = []
	for e: SimEntity in entities:
		if e.alive:
			kept.append(e)
			continue
		e.on_removed()
		if e.seen_out > 0:
			_leaving.append(e)
		else:
			e.queue_free()
	entities = kept
	ground.step()
	for f: Fighter in fighters:
		f.sync_node()
	if record_hashes:
		hash_history.append(state_hash())


func can_hit(source_slot: int, target: Fighter) -> bool:
	if target == null or target.slot == source_slot or target.is_knocked_out():
		return false
	if friendly_fire:
		return true
	var src: Fighter = fighter_in_slot(source_slot)
	return src == null or src.team != target.team


func living() -> Array[Fighter]:
	var out: Array[Fighter] = []
	for f: Fighter in fighters:
		if not f.is_knocked_out():
			out.append(f)
	return out


func enemies_of(f: Fighter) -> Array[Fighter]:
	var out: Array[Fighter] = []
	for o: Fighter in fighters:
		if can_hit(f.slot, o):
			out.append(o)
	return out


## The nearest enemy, or with `seen_only` the nearest one that `f` can make
## out: a fighter standing in steam does not count.
func nearest_enemy(f: Fighter, seen_only: bool = false) -> Fighter:
	var best: Fighter = null
	var best_d: float = INF
	for o: Fighter in enemies_of(f):
		if seen_only and ground.hides(o, f):
			continue
		var d: float = o.pos2().distance_squared_to(f.pos2())
		if d < best_d:
			best_d = d
			best = o
	return best


func emit_event(type: CombatEvent.Type, source: int = -1, target: int = -1,
		amount: float = 0.0, position: Vector3 = Vector3.ZERO, move_id: StringName = &"",
		element_id: StringName = &"", data: Dictionary = {}) -> CombatEvent:
	var e := CombatEvent.new()
	e.type = type
	e.tick = tick
	e.source = source
	e.target = target
	e.amount = amount
	e.position = position
	e.move_id = move_id
	e.element_id = element_id
	e.data = data
	events.append(e)
	if events.size() > MAX_EVENTS:
		events.pop_front()
	combat_event.emit(e)
	return e


func fire_cue(cue_name: StringName, position: Vector3, element_id: StringName = &"",
		data: Dictionary = {}) -> void:
	cue.emit(cue_name, position, element_id, data)


func covers() -> Array[Cover]:
	var out: Array[Cover] = []
	for e: SimEntity in entities:
		if e is Cover and e.alive:
			out.append(e as Cover)
	return out


func _see_out(all: bool = false) -> void:
	for i: int in range(_leaving.size() - 1, -1, -1):
		var e: SimEntity = _leaving[i]
		e.seen_out -= 1
		if all or e.seen_out <= 0:
			e.queue_free()
			_leaving.remove_at(i)
		else:
			e.see_out()


## Remove everything a round leaves behind and restore permanent cover.
func reset_round() -> void:
	decided = false
	_see_out(true)
	ground.clear()
	var kept: Array[SimEntity] = []
	for e: SimEntity in entities:
		if e.transient:
			e.alive = false
			e.on_removed()
			e.queue_free()
		else:
			kept.append(e)
			if e is Cover:
				(e as Cover).restore()
	entities = kept


## One number for the whole simulation state. Two runs that agree on this
## every tick are the same match.
func state_hash() -> int:
	var bytes := PackedByteArray()
	for f: Fighter in fighters:
		bytes.append_array(f.capture_state().encode())
	for e: SimEntity in entities:
		bytes.append_array(e.state_bytes())
	bytes.append_array(ground.encode())
	return hash(bytes)


func _separate_fighters() -> void:
	for i: int in fighters.size():
		var a: Fighter = fighters[i]
		if a.is_knocked_out():
			continue
		for j: int in range(i + 1, fighters.size()):
			var b: Fighter = fighters[j]
			if b.is_knocked_out() or absf(a.pos.y - b.pos.y) > Fighter.HEIGHT:
				continue
			var off: Vector2 = b.pos2() - a.pos2()
			var min_d: float = Fighter.RADIUS * 2.0
			var d: float = off.length()
			if d >= min_d:
				continue
			var n: Vector2 = off / d if d > 0.0001 else Vector2.RIGHT
			var push: Vector2 = n * (min_d - d) * 0.5
			a.set_pos2(collision.resolve_circle(a.pos2() - push, Fighter.RADIUS, a.pos.y))
			b.set_pos2(collision.resolve_circle(b.pos2() + push, Fighter.RADIUS, b.pos.y))
