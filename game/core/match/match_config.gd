class_name MatchConfig
extends RefCounted
## Everything needed to start a match. Duel is 2 fighters, Brawl is 3 to 6.

var combatants: Array[CombatantConfig] = []
var rounds_to_win: int = 3
var round_ticks: int = 90 * Sim.TICK_RATE
var warmup_ticks: int = 3 * Sim.TICK_RATE
var round_end_ticks: int = 150
var friendly_fire: bool = false
## Seeds bots and anything else random, so a match can be repeated exactly.
var seed_value: int = 1


## A free-for-all with one fighter per given element, each on their own team.
static func free_for_all(elements: Array[StringName], controller: StringName = &"none") -> MatchConfig:
	var cfg := MatchConfig.new()
	for i: int in elements.size():
		cfg.combatants.append(CombatantConfig.make(elements[i], controller, i, "P%d" % (i + 1)))
	return cfg


func mode_name() -> String:
	return "Duel" if combatants.size() == 2 else "Brawl"


## Problems that stop this match from starting. Empty means it is good to go.
func validate() -> PackedStringArray:
	var out := PackedStringArray()
	var n: int = combatants.size()
	if n < Sim.MIN_COMBATANTS or n > Sim.MAX_COMBATANTS:
		out.append("A match needs %d to %d fighters, got %d." % [Sim.MIN_COMBATANTS, Sim.MAX_COMBATANTS, n])
	var teams: Dictionary[int, bool] = {}
	for i: int in n:
		var c: CombatantConfig = combatants[i]
		teams[c.team] = true
		if not ElementRegistry.has_element(c.element_id):
			out.append("Fighter %d has unknown element '%s'." % [i + 1, c.element_id])
	if n >= Sim.MIN_COMBATANTS and teams.size() < 2:
		out.append("A match needs at least two sides.")
	if rounds_to_win < 1:
		out.append("rounds_to_win must be at least 1.")
	if round_ticks < 1:
		out.append("round_ticks must be at least 1.")
	return out
