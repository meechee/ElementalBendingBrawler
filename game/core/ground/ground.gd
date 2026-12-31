class_name Ground
extends RefCounted
## What the fight has left on the floor: wet ground, burning ground and
## clouds of steam. The whole state is one short list of circles, each with a
## kind, a place, a size, an owner and the ticks it has left, so it can be
## hashed, replayed and sent over a network as it stands. Attacks touch the
## floor through strike(), dash(), shot_moved() and shot_ended(); GroundRules
## says which attack does what. Raised stone is Cover, and reacts here too.
##
## The reactions, from the design bible ("The fight changes the arena"):
##   fire meets wet ground, or water meets burning ground: both are used up
##     and leave steam, which hides whoever stands in it
##   any air attack through steam clears it
##   a strong air attack across burning ground feeds the fire and takes it over
##   fire on a raised stone or a boulder makes it glow; the next hit bursts it
##   water on a raised stone turns it to mud: half as tough, half the time left

enum Kind { WET, FIRE, STEAM }

const RULES: GroundRules = preload("res://game/core/ground/rules.tres")
## Bytes one mark takes in encode(), and the few that come before the list.
const MARK_BYTES: int = 19
const HEAD_BYTES: int = 5


class Mark extends RefCounted:
	var id: int = 0
	var kind: Kind = Kind.WET
	var at: Vector2 = Vector2.ZERO
	var radius: float = 1.0
	var ticks_left: int = 0
	## Slot of the fighter it belongs to, or -1.
	var owner: int = -1
	## Wind has already fed this fire.
	var fed: bool = false

	func holds(p: Vector2, extra: float = 0.0) -> bool:
		var r: float = radius + extra
		return at.distance_squared_to(p) <= r * r


var rules: GroundRules = RULES
## Oldest first.
var marks: Array[Mark] = []
var world: SimWorld

var _next_id: int = 1


func clear() -> void:
	marks.clear()


## Once a tick, after the fighters and everything they threw have moved.
func step() -> void:
	for i: int in range(marks.size() - 1, -1, -1):
		marks[i].ticks_left -= 1
		if marks[i].ticks_left <= 0:
			marks.remove_at(i)
	if world.tick % rules.burn_every == 0:
		_burn()


func of_kind(kind: Kind) -> Array[Mark]:
	var out: Array[Mark] = []
	for m: Mark in marks:
		if m.kind == kind:
			out.append(m)
	return out


func mark_under(p: Vector2, kind: Kind) -> Mark:
	for m: Mark in marks:
		if m.kind == kind and m.holds(p):
			return m
	return null


## Burning ground here that would hurt this fighter, or null.
func fire_under(f: Fighter) -> Mark:
	for m: Mark in marks:
		if m.kind == Kind.FIRE and m.holds(f.pos2()) and world.can_hit(m.owner, f):
			return m
	return null


# --- What the floor does to fighters ---------------------------------------

func _on_wet(f: Fighter) -> bool:
	return not marks.is_empty() and f.is_grounded() and mark_under(f.pos2(), Kind.WET) != null


func walk_scale(f: Fighter) -> float:
	return rules.wet_walk if _trade(f) == rules.wet_trade and _on_wet(f) else 1.0


func breath_scale(f: Fighter) -> float:
	return rules.wet_breath if _trade(f) == rules.wet_trade and _on_wet(f) else 1.0


## True when this fighter's feet go from under them as they stop.
func slides(f: Fighter) -> bool:
	return _trade(f) not in [rules.wet_trade, rules.wet_never_slides] and _on_wet(f)


## True when `viewer` cannot make out `target` for steam: the target stands
## in a cloud, or one lies across the line between them. Whoever stands in a
## cloud sees out of it. Being in the same cloud, coming close, or the target
## attacking or being hit gives it away. Teammates always know where each
## other are.
func hides(target: Fighter, viewer: Fighter) -> bool:
	if marks.is_empty() or target == viewer or target.team == viewer.team \
			or target.shown_ticks > 0 or target.is_knocked_out():
		return false
	var from: Vector2 = viewer.pos2()
	var to: Vector2 = target.pos2()
	if from.distance_to(to) <= rules.steam_reveal:
		return false
	var hidden := false
	for m: Mark in marks:
		if m.kind != Kind.STEAM:
			continue
		if m.holds(from):
			if m.holds(to):
				return false
		elif m.holds(to) or Geometry2D.get_closest_point_to_segment(m.at, from, to) \
				.distance_to(m.at) < m.radius * rules.steam_blocks:
			hidden = true
	return hidden


func _burn() -> void:
	for f: Fighter in world.fighters:
		if f.is_knocked_out() or not f.is_grounded():
			continue
		var m: Mark = fire_under(f)
		if m != null:
			f.burn(rules.burn_damage, m.owner)


# --- What attacks do to the floor -------------------------------------------

## A close attack goes active.
func strike(f: Fighter, move: MoveData) -> void:
	var touch: Dictionary = rule_for(_trade(f), move.slot)
	if touch.get("where", "") != "front":
		return
	var from: Vector2 = f.pos2()
	var to: Vector2 = from + f.facing * float(touch.get("at", 0.0))
	# Water, flame and wind stop at cover like the strike itself.
	var stop: Dictionary = world.collision.sweep_circle(from, to, 0.05, Fighter.CHEST)
	if not stop.is_empty():
		to = stop["point"]
	# Raised stone and boulders wear down under blows as they do under shots.
	for c: Cover in _stones(to, float(touch["radius"])):
		c.take_damage(move.damage, f.slot)
	_touch(touch, _trade(f), to, f.slot, true)


func dash(f: Fighter, move: MoveData) -> void:
	var touch: Dictionary = rule_for(_trade(f), move.slot)
	if touch.get("where", "") == "start":
		_touch(touch, _trade(f), f.pos2(), f.slot, true)


## Water comes down here in such an amount that it lies.
func pour(f: Fighter, at: Vector2) -> void:
	_touch({"radius": rules.wet_radius * 0.5, "leaves": true}, _trade(f), at, f.slot, true)


func rule_for(element_id: StringName, slot: StringName) -> Dictionary:
	return rules.touches.get(StringName("%s/%s" % [element_id, slot]), {})


## A shot has flown `flown` metres, `stepped` of them this tick.
func shot_moved(touch: Dictionary, element_id: StringName, at: Vector2, flown: float,
		stepped: float, by_slot: int) -> void:
	if touch.get("where", "") != "path":
		return
	var spacing: float = touch["spacing"]
	if floori(flown / spacing) != floori((flown - stepped) / spacing):
		_touch(touch, element_id, at, by_slot, false)


## A shot has hit something or run out.
func shot_ended(touch: Dictionary, element_id: StringName, at: Vector2, by_slot: int) -> void:
	if touch.get("where", "") in ["end", "path"]:
		_touch(touch, element_id, at, by_slot, true)


## An element meets a circle of floor. `last` is where it comes to rest,
## which is where it may leave its mark.
func _touch(touch: Dictionary, element_id: StringName, at: Vector2, by_slot: int, last: bool) -> void:
	var radius: float = touch["radius"]
	var leaves: bool = last and touch.get("leaves", false)
	match element_id:
		&"water":
			for c: Cover in _stones(at, radius):
				c.soak(rules.mud_share)
			var used: bool = _boil(at, rules.wet_radius if leaves else radius, Kind.FIRE)
			if leaves and not used:
				_add(Kind.WET, at, rules.wet_radius, rules.wet_ticks, by_slot)
		&"fire":
			for c: Cover in _stones(at, radius):
				c.heat(rules.glow_ticks)
			var used: bool = _boil(at, rules.fire_radius if leaves else radius, Kind.WET)
			if leaves and not used:
				_add(Kind.FIRE, at, rules.fire_radius, rules.fire_ticks, by_slot)
		&"air":
			_blow(at, radius, touch.get("feeds", false), by_slot)


## Fire on water or water on fire. The marks of `kind` that are touched are
## used up and leave one cloud of steam. Returns true if there were any.
func _boil(at: Vector2, radius: float, kind: Kind) -> bool:
	var met: Array[Mark] = []
	for m: Mark in marks:
		if m.kind == kind and m.holds(at, radius):
			met.append(m)
	if met.is_empty():
		return false
	var nearest: Mark = met[0]
	for m: Mark in met:
		marks.erase(m)
		if m.at.distance_squared_to(at) < nearest.at.distance_squared_to(at):
			nearest = m
	_add(Kind.STEAM, nearest.at, rules.steam_radius, rules.steam_ticks, -1)
	return true


func _blow(at: Vector2, radius: float, feeds: bool, by_slot: int) -> void:
	for m: Mark in marks.duplicate():
		if not m.holds(at, radius):
			continue
		if m.kind == Kind.STEAM:
			marks.erase(m)
			_cue(&"steam_cleared", m.at)
		elif m.kind == Kind.FIRE and feeds and not m.fed:
			m.fed = true
			m.radius = rules.fed_radius
			m.ticks_left += rules.fed_ticks
			m.owner = by_slot
			_keep_within(Kind.FIRE, by_slot)
			_cue(&"fire_fed", m.at)


## Raised stones and boulders a circle on the floor touches.
func _stones(at: Vector2, radius: float) -> Array[Cover]:
	var out: Array[Cover] = []
	for c: Cover in world.covers():
		if c.is_solid() and c.kind in [Cover.Kind.RAISED, Cover.Kind.BOULDER] \
				and world.collision.touches(c.obstacle, at, radius):
			out.append(c)
	return out


func _add(kind: Kind, at: Vector2, radius: float, ticks: int, by_slot: int) -> void:
	var m := Mark.new()
	m.id = _next_id
	_next_id += 1
	m.kind = kind
	m.at = at.limit_length(world.collision.arena_radius - 0.2)
	m.radius = radius
	m.ticks_left = ticks
	m.owner = by_slot
	marks.append(m)
	_keep_within(kind, by_slot)
	_cue([&"splash", &"fire_laid", &"steam"][kind], m.at)


## Hold a kind of mark to its limits: a fighter's own oldest goes first, then
## the oldest in the arena.
func _keep_within(kind: Kind, by_slot: int) -> void:
	var mine: Array[Mark] = []
	var all: Array[Mark] = of_kind(kind)
	for m: Mark in all:
		if m.owner == by_slot:
			mine.append(m)
	var own_limit: int = 99
	var arena_limit: int = rules.steam_in_arena
	match kind:
		Kind.WET:
			own_limit = rules.wet_per_fighter
			arena_limit = rules.wet_in_arena
		Kind.FIRE:
			own_limit = rules.fires_per_fighter
			arena_limit = rules.fires_in_arena
	if mine.size() > own_limit:
		marks.erase(mine[0])
	elif all.size() > arena_limit:
		marks.erase(all[0])


func _trade(f: Fighter) -> StringName:
	return f.element.id if f.element != null else &""


func _cue(cue_name: StringName, at: Vector2) -> void:
	world.fire_cue(cue_name, Vector3(at.x, 0.0, at.y))


# --- State -------------------------------------------------------------------

## The whole floor as bytes: for state hashes now, and a network snapshot
## later.
func encode() -> PackedByteArray:
	var s := StreamPeerBuffer.new()
	s.put_u32(_next_id)
	s.put_u8(marks.size())
	for m: Mark in marks:
		s.put_u16(m.id & 0xffff)
		s.put_u8(m.kind)
		s.put_8(m.owner)
		s.put_u8(1 if m.fed else 0)
		s.put_float(m.at.x)
		s.put_float(m.at.y)
		s.put_float(m.radius)
		s.put_u16(m.ticks_left)
	return s.data_array


func decode(bytes: PackedByteArray) -> void:
	var s := StreamPeerBuffer.new()
	s.data_array = bytes
	_next_id = s.get_u32()
	marks.clear()
	for i: int in s.get_u8():
		var m := Mark.new()
		m.id = s.get_u16()
		m.kind = s.get_u8() as Kind
		m.owner = s.get_8()
		m.fed = s.get_u8() == 1
		m.at = Vector2(s.get_float(), s.get_float())
		m.radius = s.get_float()
		m.ticks_left = s.get_u16()
		marks.append(m)
