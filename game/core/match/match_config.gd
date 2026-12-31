class_name MatchConfig
extends RefCounted
## Everything needed to start a match. Duel is 2 fighters, Brawl is 3 to 6.

var combatants: Array[CombatantConfig] = []
var rounds_to_win: int = 3
## Health each fighter starts a round with.
var health: float = Fighter.MAX_HEALTH
var round_ticks: int = 90 * Sim.TICK_RATE
var warmup_ticks: int = 3 * Sim.TICK_RATE
## The first round can take longer, for introductions. 0 means the same.
var first_warmup_ticks: int = 0
var round_end_ticks: int = 150
var friendly_fire: bool = false
## Health in a duel. Two people deal damage faster than a six-way brawl
## spreads it: with 100, bot duels between Stonewrights end in half a minute,
## and with this most of them last 40 to 60 seconds (tools/duel_stats.gd).
const DUEL_HEALTH: float = 180.0
## Seeds bots and anything else random, so a match can be repeated exactly.
var seed_value: int = 1


## A free-for-all with one fighter per given element, each on their own team.
static func free_for_all(elements: Array[StringName], controller: StringName = &"none") -> MatchConfig:
	var cfg := MatchConfig.new()
	for i: int in elements.size():
		cfg.combatants.append(CombatantConfig.make(elements[i], controller, i, "P%d" % (i + 1)))
	return cfg


## One against one, first to three rounds: the mode the proof of concept is
## built around.
static func duel(mine: StringName, theirs: StringName) -> MatchConfig:
	var cfg: MatchConfig = free_for_all([mine, theirs])
	cfg.health = DUEL_HEALTH
	cfg.warmup_ticks = 80
	cfg.round_end_ticks = 170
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
	if health <= 0.0:
		out.append("health must be above 0.")
	if round_ticks < 1:
		out.append("round_ticks must be at least 1.")
	return out
