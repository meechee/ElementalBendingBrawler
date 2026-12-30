class_name TestCase
extends Node
## Base class for tests. A test file is tests/<layer>/test_*.gd extending
## this; every method named test_* is one test and gets a fresh instance.
## Tests may `await`. Use the helpers below; a failed check never stops the
## test, so one run reports everything that is wrong.

var failures: PackedStringArray = PackedStringArray()
var checks: int = 0


func check(condition: bool, message: String = "condition was false") -> bool:
	checks += 1
	if not condition:
		failures.append(message)
	return condition


func eq(actual: Variant, expected: Variant, what: String = "") -> bool:
	return check(actual == expected, "%s: expected %s, got %s" % [what, str(expected), str(actual)])


func near(actual: float, expected: float, tolerance: float, what: String = "") -> bool:
	return check(absf(actual - expected) <= tolerance,
		"%s: expected %s (within %s), got %s" % [what, str(expected), str(tolerance), str(actual)])


# --- Simulation helpers ---------------------------------------------------

## A bare world: a 18 m circle with no cover.
func make_world() -> SimWorld:
	var w := SimWorld.new()
	add_child(w)
	return w


## A fighter driven by a ScriptedInputSource (returned by `script_of`).
func add_fighter(w: SimWorld, element_id: StringName, at: Vector2, team: int = -1,
		face: Vector2 = Vector2(0, -1)) -> Fighter:
	var f := Fighter.new()
	f.slot = w.fighters.size()
	f.team = team if team >= 0 else f.slot
	f.display_name = "T%d" % f.slot
	f.input_source = ScriptedInputSource.new()
	f.set_element(ElementRegistry.get_element(element_id))
	w.add_fighter(f)
	f.reset_for_round(at, face)
	return f


func script_of(f: Fighter) -> ScriptedInputSource:
	return f.input_source as ScriptedInputSource


func step(w: SimWorld, ticks: int = 1) -> void:
	for i: int in ticks:
		w.step()


func events_of(w: SimWorld, type: CombatEvent.Type) -> Array[CombatEvent]:
	var out: Array[CombatEvent] = []
	for e: CombatEvent in w.events:
		if e.type == type:
			out.append(e)
	return out


## A full match on the Quarrelstone with no drawing, stepped by hand.
func make_match(cfg: MatchConfig) -> BrawlMatch:
	var w := SimWorld.new()
	add_child(w)
	var arena := Quarrelstone.new()
	add_child(arena)
	arena.build(w, false)
	var m := BrawlMatch.new()
	m.auto_step = false
	add_child(m)
	var problems: PackedStringArray = m.setup(cfg, w, arena)
	check(problems.is_empty(), "match setup problems: %s" % ", ".join(problems))
	return m


func bot_config(elements: Array[StringName], seed_value: int) -> MatchConfig:
	var cfg: MatchConfig = MatchConfig.free_for_all(elements, &"bot")
	cfg.seed_value = seed_value
	for i: int in cfg.combatants.size():
		cfg.combatants[i].input_source = SparringBot.new(seed_value * 31 + i * 7919 + 1)
	return cfg
