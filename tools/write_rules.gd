extends SceneTree
## Writes every number the fight runs on out of the game's own files:
## docs/rules/rules.json for another program to read, and the tables at the
## end of docs/COMBAT_RULES.md for people. Run it after changing a number:
##
##   godot --headless --path . -s tools/write_rules.gd

const JSON_AT: String = "res://docs/rules/rules.json"
const PAGE_AT: String = "res://docs/COMBAT_RULES.md"
const MARK: String = "<!-- Written by tools/write_rules.gd from here on. -->"
## Left over in the move files and read by nothing, or only by the drawing.
const NOT_RULES: Array[String] = ["rock_lifetime", "rock_toughness", "slab_lifetime", "slab_toughness",
	"slab_depth", "slab_width", "wall_height", "blow", "lash", "stamps"]
## Moves whose radius or width is their own behaviour's business.
const HAS_RADIUS: Array[StringName] = [&"earth_heave_the_lintel", &"earth_quarry_day", &"fire_flue_jump"]
const HAS_ARC: Array[StringName] = [&"fire_backdraft", &"fire_firing_day"]


func _initialize() -> void:
	var all: Dictionary = {
		"units": "Times in ticks, 60 a second. Lengths in metres, speeds in metres a second, angles in degrees unless a name says otherwise.",
		"fighter": _numbers(Fighter),
		"links": _numbers(Links),
		"burst_of_movement": _numbers(Stride),
		"aim_help": _numbers(LocalInputSource),
		"duel": _duel(),
		"trades": _trades(),
		"floor": _floor(),
		"arena": _arena(),
		"bots": _numbers(DuelistBot),
		"camera": _numbers(FollowCamera),
		"camera_feel": _numbers(CameraFeel),
		"knockout_scene": _numbers(DuelDirector),
	}
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(JSON_AT.get_base_dir()))
	FileAccess.open(JSON_AT, FileAccess.WRITE).store_string(JSON.stringify(all, "  ", false) + "\n")
	var page: String = FileAccess.get_file_as_string(PAGE_AT)
	page = page.get_slice(MARK, 0) + MARK + "\n\n" + _tables(all)
	FileAccess.open(PAGE_AT, FileAccess.WRITE).store_string(page)
	print("written: %s and %s" % [JSON_AT, PAGE_AT])
	quit()


## The constants of a script that are numbers, or lists of them.
func _numbers(script: Script) -> Dictionary:
	var out: Dictionary = {}
	var map: Dictionary = script.get_script_constant_map()
	for key: String in map:
		if typeof(map[key]) in [TYPE_INT, TYPE_FLOAT, TYPE_VECTOR2, TYPE_VECTOR2I, TYPE_ARRAY]:
			out[key.to_lower()] = _plain(map[key])
	return out


## Something JSON can hold, without the noise of stored floats.
func _plain(v: Variant) -> Variant:
	match typeof(v):
		TYPE_FLOAT:
			return snappedf(v, 0.0001)
		TYPE_VECTOR2, TYPE_VECTOR2I:
			return [_plain(v.x), _plain(v.y)]
		TYPE_STRING_NAME:
			return String(v)
		TYPE_ARRAY:
			return (v as Array).map(_plain)
		TYPE_DICTIONARY:
			var out: Dictionary = {}
			for key: Variant in v:
				out[String(key)] = _plain(v[key])
			return out
		TYPE_OBJECT:
			return _blow(v) if v is MoveData else null
	return v


## One blow of a move: only what the rules read of it.
func _blow(m: MoveData) -> Dictionary:
	var by: MoveBehaviour = m.behaviour.new() if m.behaviour != null else null
	var thrown: bool = by is ProjectileMove or m.id in [&"earth_stomp_and_send", &"earth_terrace"] or m.behaviour == null and m.slot == &"signature"
	var fields: Array[String] = ["cooldown"]
	if m.slot != Sim.SLOT_GUARD:
		# A guard is up on the tick the button goes down.
		fields = ["startup", "active", "recovery", "cooldown", "move_scale"]
	if m.damage > 0.0 or m.slot == Sim.SLOT_GUARD:
		fields.append_array(["damage", "knockback", "lift", "hitstun", "hit_pause", "breaks_guard", "stands"])
	fields.append("reach")
	if thrown or m.id in HAS_RADIUS:
		fields.append("radius")
	if thrown:
		fields.append("speed")
	if by is StrikeMove or m.id in HAS_ARC:
		fields.append("arc_degrees")
	fields.append_array(["breath_cost", "focus_cost"])
	var out: Dictionary = {}
	for field: String in fields:
		out[field] = _plain(m.get(field))
	if m.slips != Vector2i.ZERO:
		out["safe_from"] = m.slips.x
		out["safe_until"] = m.slips.y
	var extras: Dictionary = {}
	for key: String in m.params:
		if key not in NOT_RULES:
			extras[key] = _plain(m.params[key])
	out["extras"] = extras
	return out


func _trades() -> Dictionary:
	var out: Dictionary = {}
	for id: StringName in ElementRegistry.ORDER:
		var def: ElementDef = ElementRegistry.get_element(id)
		var moves: Dictionary = {}
		for slot: StringName in Sim.SLOTS:
			var m: MoveData = def.moves[slot]
			var blows: Array = [_blow(m)]
			for changes: Dictionary in m.string:
				blows.append(_blow(m.changed(changes)))
			moves[String(slot)] = {"name": m.display_name, "blows": blows}
		out[String(id)] = {
			"trade": def.trade_name,
			"walk_speed": _plain(Fighter.WALK_SPEED * def.walk_speed_scale),
			"run_speed": _plain(Fighter.WALK_SPEED * def.walk_speed_scale * Fighter.RUN_SCALE),
			"moves": moves,
		}
	return out


func _duel() -> Dictionary:
	var cfg: MatchConfig = MatchConfig.duel(&"earth", &"earth")
	return {"health": cfg.health, "rounds_to_win": cfg.rounds_to_win, "round_ticks": cfg.round_ticks,
		"countdown_ticks": cfg.warmup_ticks, "after_round_ticks": cfg.round_end_ticks}


func _floor() -> Dictionary:
	var out: Dictionary = {}
	for p: Dictionary in Ground.RULES.get_property_list():
		if p["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE and p["usage"] & PROPERTY_USAGE_STORAGE:
			out[p["name"]] = _plain(Ground.RULES.get(p["name"]))
	return out


func _arena() -> Dictionary:
	var w := SimWorld.new()
	var arena := Quarrelstone.new()
	arena.build(w, false)
	var stones: Array = []
	for c: Cover in w.covers():
		var o: CollisionWorld.Obstacle = c.obstacle
		var one: Dictionary = {"kind": String(Cover.Kind.keys()[c.kind]).to_lower(), "at": _plain(o.center), "height": _plain(o.height)}
		if o.shape == CollisionWorld.Shape.CIRCLE:
			one["radius"] = _plain(o.radius)
		else:
			one["half_size"] = _plain(o.half_extents)
			one["turned_degrees"] = _plain(rad_to_deg(o.rotation))
		one["durability"] = c.max_durability
		one["cracks_at"] = c.crack_at
		one["comes_back_after"] = c.respawn_ticks
		stones.append(one)
	var starts: Dictionary = {}
	for count: int in range(Sim.MIN_COMBATANTS, Sim.MAX_COMBATANTS + 1):
		starts[str(count)] = arena.spawn_points(count).map(func(s: Dictionary) -> Variant: return _plain(s["position"]))
	var out: Dictionary = {"radius": arena.radius, "starts_facing_the_middle": starts, "cover": stones}
	arena.free()
	w.free()
	return out


# --- the page ---------------------------------------------------------------

func _tables(all: Dictionary) -> String:
	var out: String = "## Every move\n\n" \
		+ "Startup, active and recovery are ticks; 60 are a second. \"Lands\" is the startup in seconds. A move with\n" \
		+ "several blows has a line for each. What the extras mean is under \"The four trades\" above.\n"
	for id: String in all["trades"]:
		var trade: Dictionary = all["trades"][id]
		out += "\n### %s, %s: walks %s m/s, runs %s m/s\n\n" % [trade["trade"], id, _short(trade["walk_speed"]), _short(trade["run_speed"])]
		out += "| Move | Button | Startup | Active | Recovery | Lands | Damage | Push | Lift | Daze | Pause | Reach | Radius | Speed | Costs | Walk | Notes |\n"
		out += "|---|---" + "|---:".repeat(14) + "|---|\n"
		for slot: String in trade["moves"]:
			var move: Dictionary = trade["moves"][slot]
			var blows: Array = move["blows"]
			for i: int in blows.size():
				out += _line(move["name"] + (" %d" % (i + 1) if blows.size() > 1 else ""), slot, blows[i])
			var up: Variant = (blows[0]["extras"] as Dictionary).get("updraft")
			if up != null:
				out += _line("Updraft (stick at rest)", slot, up)
	out += "\n## The arena's cover\n\n| Kind | At (x, z) | Size | Height | Durability | Cracks at | Comes back |\n|---|---|---|---:|---:|---:|---|\n"
	for c: Dictionary in all["arena"]["cover"]:
		var wide: String = "radius %s" % _short(c["radius"]) if c.has("radius") else \
			"%s by %s, turned %s°" % [_short(c["half_size"][0] * 2.0), _short(c["half_size"][1] * 2.0), _short(c["turned_degrees"])]
		out += "| %s | %s, %s | %s | %s | %s | %s | %s |\n" % [String(c["kind"]).replace("_", " "), _short(c["at"][0]), _short(c["at"][1]), wide,
			_short(c["height"]), _short(c["durability"]) if c["durability"] > 0.0 else "never breaks",
			_short(c["cracks_at"]) if c["cracks_at"] > 0.0 else "", "after %s s" % _short(c["comes_back_after"] / 60.0) if c["comes_back_after"] > 0 else "next round" if c["durability"] > 0.0 else ""]
	return out


func _line(name: String, slot: String, b: Dictionary) -> String:
	var costs: String = "%s focus" % _short(b["focus_cost"]) if b["focus_cost"] > 0.0 else "%s breath" % _short(b["breath_cost"]) if b["breath_cost"] > 0.0 else ""
	var notes: PackedStringArray = []
	if b.get("breaks_guard", false):
		notes.append("breaks a guard")
	if b.get("stands", 0.0) > 0.0:
		notes.append("not stopped by %s or less" % _short(b["stands"]))
	if b.has("safe_from"):
		notes.append("safe from tick %d up to %d" % [b["safe_from"], b["safe_until"]])
	if b.has("arc_degrees"):
		notes.append("%s° wide" % _short(b["arc_degrees"]))
	if b["cooldown"] > 0:
		notes.append("%d ticks before the next" % b["cooldown"])
	for key: String in b["extras"]:
		if b["extras"][key] is not Dictionary:
			notes.append("%s %s" % [key, _short(b["extras"][key])])
	var cells: PackedStringArray = [name, slot]
	for key: String in ["startup", "active", "recovery"]:
		cells.append(_short(b[key]) if b.has(key) else "")
	cells.append(String.num(b["startup"] / 60.0, 2) + " s" if b.has("startup") else "")
	for key: String in ["damage", "knockback", "lift", "hitstun", "hit_pause", "reach", "radius", "speed"]:
		cells.append(_short(b[key]) if b.get(key) else "")
	cells.append(costs)
	cells.append(_short(b["move_scale"]) if b.has("move_scale") else "")
	cells.append("; ".join(notes))
	return "| " + " | ".join(cells) + " |\n"


func _short(v: Variant) -> String:
	if v is Array:
		return ", ".join((v as Array).map(_short))
	return String.num(v, 2).trim_suffix(".0") if v is float else str(v)
