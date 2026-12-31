class_name Cover
extends SimEntity
## A piece of cover: something to hide behind that blocks movement and shots.
## Breakable cover goes whole -> cracked -> rubble. Rubble blocks nothing.

enum Kind { PILLAR, LOW_WALL, BOULDER, RAISED }
enum State { WHOLE, CRACKED, RUBBLE }

signal state_changed(state: State)

var kind: Kind = Kind.PILLAR
## 0 means unbreakable.
var max_durability: float = 0.0
var durability: float = 0.0
var crack_at: float = 0.0
var state: State = State.WHOLE
var obstacle: CollisionWorld.Obstacle
## Ticks until rubble comes back. 0 means it stays rubble until the round ends.
var respawn_ticks: int = 0
## Ticks until this piece crumbles on its own. 0 means never.
var lifetime: int = 0
var owner_slot: int = -1
var spawn_tick: int = 0

var _respawn_left: int = 0
var _life_left: int = 0


func configure(cover_kind: Kind, toughness: float, cracks_at: float) -> void:
	kind = cover_kind
	max_durability = toughness
	durability = toughness
	crack_at = cracks_at
	transient = cover_kind == Kind.RAISED


## Earth made by a fighter. Capped per world: the oldest piece crumbles first.
static func spawn_raised(w: SimWorld, center: Vector2, radius: float, height: float,
		toughness: float, life_ticks: int, by_slot: int) -> Cover:
	var c := Cover.new()
	c.configure(Kind.RAISED, toughness, 0.0)
	c.lifetime = life_ticks
	c._life_left = life_ticks
	c.owner_slot = by_slot
	c.spawn_tick = w.tick
	c.position = Vector3(center.x, 0.0, center.y)
	c.obstacle = w.collision.add_circle(center, radius, height, c)
	w.spawn(c)
	c.reset_physics_interpolation()
	var raised: Array[Cover] = []
	for other: Cover in w.covers():
		if other.kind == Kind.RAISED and other.state != State.RUBBLE:
			raised.append(other)
	if raised.size() > SimWorld.MAX_RAISED_COVER:
		raised.sort_custom(func(a: Cover, b: Cover) -> bool: return a.spawn_tick < b.spawn_tick)
		raised[0].crumble(-1)
	return c


func is_solid() -> bool:
	return alive and state != State.RUBBLE


func take_damage(amount: float, source_slot: int) -> void:
	if max_durability <= 0.0 or state == State.RUBBLE or amount <= 0.0:
		return
	durability = maxf(0.0, durability - amount)
	if durability <= 0.0:
		crumble(source_slot)
	elif durability <= crack_at and state == State.WHOLE:
		_set_state(State.CRACKED, source_slot)


func crumble(source_slot: int, sent: bool = false) -> void:
	if state == State.RUBBLE:
		return
	durability = 0.0
	_respawn_left = respawn_ticks
	_set_state(State.RUBBLE, source_slot, sent)
	if kind == Kind.RAISED:
		alive = false


## Taken out of play without rubble, for example a boulder that was thrown.
## The effects layer hears "cover_sent", not "cover_rubble": the stone left
## whole, it did not break.
func consume(source_slot: int) -> void:
	crumble(source_slot, true)
	for n: StringName in [&"Rubble"]:
		var node: Node3D = get_node_or_null(NodePath(n))
		if node != null:
			node.visible = false


func restore() -> void:
	if kind == Kind.RAISED:
		return
	durability = max_durability
	_respawn_left = 0
	if state != State.WHOLE:
		_set_state(State.WHOLE, -1)


func sim_step() -> void:
	if lifetime > 0 and state != State.RUBBLE:
		_life_left -= 1
		if _life_left <= 0:
			crumble(-1)
	if state == State.RUBBLE and _respawn_left > 0:
		_respawn_left -= 1
		if _respawn_left == 0 and not _occupied():
			restore()
		elif _respawn_left == 0:
			_respawn_left = Sim.TICK_RATE


func on_removed() -> void:
	if obstacle != null and world != null:
		world.collision.remove(obstacle)


func state_bytes() -> PackedByteArray:
	var s := StreamPeerBuffer.new()
	s.put_u8(kind)
	s.put_u8(state)
	s.put_float(durability)
	s.put_u16(_life_left)
	s.put_u16(_respawn_left)
	return s.data_array


func _set_state(new_state: State, source_slot: int, sent: bool = false) -> void:
	state = new_state
	if obstacle != null:
		obstacle.enabled = new_state != State.RUBBLE
	_show_state()
	state_changed.emit(new_state)
	if world != null:
		world.emit_event(CombatEvent.Type.COVER_CHANGED, source_slot, -1, durability, position,
			&"", &"", {"kind": kind, "state": new_state})
		world.fire_cue(&"cover_sent" if sent else &"cover_" + StringName(State.keys()[new_state].to_lower()),
			position)


## Cover draws itself as up to three child nodes named Whole, Cracked, Rubble.
func _show_state() -> void:
	var names: Array[StringName] = [&"Whole", &"Cracked", &"Rubble"]
	for i: int in names.size():
		var node: Node3D = get_node_or_null(NodePath(names[i]))
		if node == null:
			continue
		var want: bool = i == state
		# A piece with no cracked drawing keeps showing the whole one.
		if i == State.WHOLE and state == State.CRACKED and get_node_or_null(^"Cracked") == null:
			want = true
		node.visible = want


## True while a fighter stands where this piece would come back.
func _occupied() -> bool:
	if obstacle == null or world == null:
		return false
	obstacle.enabled = true
	var blocked := false
	for f: Fighter in world.fighters:
		if world.collision.resolve_circle(f.pos2(), Fighter.RADIUS, f.pos.y) != f.pos2():
			blocked = true
			break
	obstacle.enabled = false
	return blocked
