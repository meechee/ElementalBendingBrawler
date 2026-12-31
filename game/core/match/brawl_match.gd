class_name BrawlMatch
extends Node
## Runs rounds on top of a SimWorld: countdown, fight, round end, match end.
## `step()` advances one tick. In a running game `_physics_process` calls it;
## tests and bot soaks call it directly, thousands of times a second.

enum Phase { IDLE, WARMUP, FIGHT, ROUND_END, MATCH_END }

signal phase_changed(phase: Phase)
signal round_started(number: int)
## winner_team is -1 for a draw.
signal round_ended(winner_team: int)
signal match_ended(winner_team: int)

const DRAW: int = -1

var config: MatchConfig
var world: SimWorld
var arena: Arena
var phase: Phase = Phase.IDLE
var round_number: int = 0
var round_ticks_left: int = 0
var phase_ticks_left: int = 0
var wins: Dictionary[int, int] = {}
var last_round_winner: int = DRAW
var match_winner: int = DRAW
## Turn off to step by hand.
var auto_step: bool = true

var _spawns: Array[Dictionary] = []


## Build the fighters and get ready for round one. Returns the problems that
## stopped it, or an empty list.
func setup(match_config: MatchConfig, sim_world: SimWorld, match_arena: Arena) -> PackedStringArray:
	var problems: PackedStringArray = match_config.validate()
	if not problems.is_empty():
		return problems
	config = match_config
	world = sim_world
	arena = match_arena
	world.friendly_fire = config.friendly_fire
	_spawns = arena.spawn_points(config.combatants.size())
	wins.clear()
	for i: int in config.combatants.size():
		var c: CombatantConfig = config.combatants[i]
		var f := Fighter.new()
		f.name = "Fighter%d" % (i + 1)
		f.slot = i
		f.team = c.team
		f.display_name = c.display_name if c.display_name != "" else "P%d" % (i + 1)
		f.look = c.look
		f.input_source = c.input_source if c.input_source != null else InputSource.new()
		f.max_health = config.health
		f.set_element(ElementRegistry.get_element(c.element_id))
		world.add_fighter(f)
		wins[c.team] = 0
	_begin_round()
	return problems


func _physics_process(_delta: float) -> void:
	if auto_step and world != null:
		step()


func step() -> void:
	match phase:
		Phase.IDLE, Phase.MATCH_END:
			world.step()
		Phase.WARMUP:
			world.step()
			phase_ticks_left -= 1
			if phase_ticks_left <= 0:
				_set_control(true)
				_set_phase(Phase.FIGHT)
		Phase.FIGHT:
			world.step()
			round_ticks_left -= 1
			_check_round_over()
		Phase.ROUND_END:
			world.step()
			phase_ticks_left -= 1
			if phase_ticks_left <= 0:
				if match_winner != DRAW:
					_set_phase(Phase.MATCH_END)
					world.emit_event(CombatEvent.Type.MATCH_OVER, -1, -1, 0.0, Vector3.ZERO, &"",
						&"", {"team": match_winner})
					match_ended.emit(match_winner)
				else:
					_begin_round()


func seconds_left() -> int:
	return ceili(Sim.seconds(round_ticks_left))


func teams_alive() -> Array[int]:
	var out: Array[int] = []
	for f: Fighter in world.living():
		if not out.has(f.team):
			out.append(f.team)
	return out


func fighters_on(team: int) -> Array[Fighter]:
	var out: Array[Fighter] = []
	for f: Fighter in world.fighters:
		if f.team == team:
			out.append(f)
	return out


func _begin_round() -> void:
	round_number += 1
	world.reset_round()
	for i: int in world.fighters.size():
		var spawn: Dictionary = _spawns[i]
		world.fighters[i].reset_for_round(spawn["position"], spawn["facing"])
	_set_control(false)
	round_ticks_left = config.round_ticks
	phase_ticks_left = config.first_warmup_ticks if round_number == 1 and config.first_warmup_ticks > 0 \
		else config.warmup_ticks
	_set_phase(Phase.WARMUP)
	world.emit_event(CombatEvent.Type.ROUND_STARTED, -1, -1, float(round_number))
	round_started.emit(round_number)
	if phase_ticks_left <= 0:
		_set_control(true)
		_set_phase(Phase.FIGHT)


func _check_round_over() -> void:
	var alive: Array[int] = teams_alive()
	var winner: int = DRAW
	if alive.size() > 1 and round_ticks_left > 0:
		return
	if alive.size() == 1:
		winner = alive[0]
	elif alive.size() > 1:
		winner = _healthiest_team(alive)
	_end_round(winner)


## Time ran out: the side with the most health left takes the round. A tie
## is a draw and nobody scores.
func _healthiest_team(alive: Array[int]) -> int:
	var best: int = DRAW
	var best_health: float = -1.0
	var tied := false
	for team: int in alive:
		var total: float = 0.0
		for f: Fighter in fighters_on(team):
			total += f.health
		if total > best_health + 0.001:
			best_health = total
			best = team
			tied = false
		elif absf(total - best_health) <= 0.001:
			tied = true
	return DRAW if tied else best


func _end_round(winner: int) -> void:
	last_round_winner = winner
	world.decided = true
	_set_control(false)
	if winner != DRAW:
		wins[winner] += 1
		if wins[winner] >= config.rounds_to_win:
			match_winner = winner
	phase_ticks_left = config.round_end_ticks
	_set_phase(Phase.ROUND_END)
	world.emit_event(CombatEvent.Type.ROUND_OVER, -1, -1, float(round_number), Vector3.ZERO, &"",
		&"", {"team": winner})
	round_ended.emit(winner)
	if config.round_end_ticks <= 0:
		step()


func _set_control(enabled: bool) -> void:
	for f: Fighter in world.fighters:
		f.control_enabled = enabled


func _set_phase(p: Phase) -> void:
	phase = p
	phase_changed.emit(p)
