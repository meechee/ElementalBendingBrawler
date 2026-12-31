class_name Projectile
extends SimEntity
## Something thrown. It follows a scripted path (straight, or a steady bend)
## at a fixed height and stops at the first cover, wall or enemy it meets.

var pos: Vector3 = Vector3.ZERO
var dir: Vector2 = Vector2(0, -1)
var speed: float = 20.0
var radius: float = 0.3
var ticks_left: int = 60
## Radians a tick, and the ticks it goes on bending: 0 for as long as it flies.
var curve: float = 0.0
var bends_for: int = 0
var hit: HitInfo
var owner_slot: int = -1
var element_id: StringName = &""
## A sent rock: it breaks any raised stone it hits, however tough.
var smashes: bool = false
## Beyond this many metres it lands with only far_scale of its damage.
## 0: the same at any distance.
var far_from: float = 0.0
var far_scale: float = 1.0
## How many times it can still glance off cover instead of stopping there.
var skips: int = 0
## Told about every fighter it hits: func(target: Fighter, result).
var on_struck: Callable
## How far it may fly, metres.
var reach: float = 0.0
## Wherever it ends it goes off, this many metres round. 0: it does not.
var bursts: float = 0.0

## How much of a shot's width counts against cover it was already touching
## when it was thrown. A wide wave cast from beside a boulder is not stopped
## by that boulder, and it still cannot be thrown through it.
const CORE_RADIUS: float = 0.1
## Cover this near the shot at the throw counts as touched.
const GRAZE_SLACK: float = 0.05
const TOUCH: float = 0.02
## How much further than the rules it is shown going, metres: they stop it where
## its round edge meets a fighter's, which is a hand's breadth off the body.
const TO_THE_BODY: float = 0.27
const TO_THE_ARMS: float = 0.08
## Ticks it takes to thin out at the end of its reach, if its drawing can.
const THINS_OUT: int = 8
## How far the arena wall bows away from a shot thrown along it, metres.
const EDGE_BOW: float = 0.5
var _grazed: Array[CollisionWorld.Obstacle] = []
var _grazed_edge: bool = false
## What this shot does to the floor (see GroundRules.touches), and how far it
## has flown, for one that touches the floor along its way.
var _touch: Dictionary = {}
var _flown: float = 0.0


## Build and spawn a projectile for `data`, starting just in front of
## `origin` (ground plane) and flying along `direction`.
static func launch(owner: Fighter, data: MoveData, origin: Vector2, direction: Vector2,
		bend: float = 0.0) -> Projectile:
	var p := Projectile.new()
	p.dir = direction.normalized()
	p.speed = data.speed
	p.radius = data.radius
	p.curve = bend
	p.reach = data.reach
	p.ticks_left = maxi(1, ceili(data.reach / (data.speed * Sim.DT)))
	p.hit = HitInfo.from_move(data, owner, p.dir)
	p.skips = int(data.params.get("skips", 0))
	p.far_from = float(data.params.get("far_from", 0.0))
	p.far_scale = float(data.params.get("far_scale", 1.0))
	p.owner_slot = owner.slot
	p.element_id = owner.element.id if owner.element != null else &""
	p.pos = Vector3(origin.x, Fighter.CHEST, origin.y)
	p.position = p.pos
	var visual: Node3D
	if data.effect != null:
		visual = data.effect.new()
		if visual.has_method(&"setup"):
			visual.call(&"setup", owner.element, data)
	else:
		visual = _default_visual(owner.element, data)
	p.add_child(visual)
	p._touch = owner.world.ground.rule_for(p.element_id, data.slot)
	owner.world.spawn(p)
	p._note_grazed()
	p.rotation.y = atan2(-p.dir.x, -p.dir.y)
	p.reset_physics_interpolation()
	owner.world.fire_cue(&"launch", p.pos, p.element_id, {"move": data.id, "slot": owner.slot})
	return p


## A guard has caught it and it flies on another way, as `by`'s own. Only a
## plain guard stops it now, so two guards cannot pass it to and fro for ever.
func turn(by: Fighter, way: Vector2) -> void:
	alive = true
	dir = way.normalized()
	curve = 0.0
	owner_slot = by.slot
	hit = hit.copy()
	hit.source = by.slot
	hit.answer = true
	hit.shot = null
	hit.use = by.world.tick
	on_struck = Callable()
	ticks_left = maxi(1, ceili(reach / (speed * Sim.DT)))
	_flown = 0.0
	rotation.y = atan2(-dir.x, -dir.y)
	world.fire_cue(&"turned", pos, by.element.id if by.element != null else &"", {"slot": by.slot, "facing": dir})


## This shot still reacts with the marks it meets, but leaves none itself.
func leave_no_mark() -> void:
	_touch = _touch.duplicate()
	_touch.erase("leaves")


func sim_step() -> void:
	if curve != 0.0:
		dir = dir.rotated(curve)
		if bends_for > 0:
			bends_for -= 1
			if bends_for == 0:
				curve = 0.0
	var a := Vector2(pos.x, pos.z)
	var b: Vector2 = a + dir * speed * Sim.DT
	var best_t: float = 2.0
	var struck: Fighter = null
	var sweep: Dictionary = world.collision.sweep_circle(a, b, radius, pos.y, _grazed,
		minf(radius, CORE_RADIUS), _grazed_edge)
	if not sweep.is_empty():
		best_t = sweep["t"]
	for f: Fighter in world.fighters:
		if not world.can_hit(owner_slot, f):
			continue
		if pos.y < f.pos.y - radius or pos.y > f.pos.y + Fighter.HEIGHT + radius:
			continue
		var t: float = _ray_circle(a, b - a, f.pos2(), Fighter.RADIUS + radius)
		if f.is_untouchable():
			if t >= 0.0:
				f.slip_past(owner_slot)
			continue
		if t >= 0.0 and t < best_t:
			best_t = t
			struck = f
	if best_t <= 1.0 and struck == null and _skip(sweep, a, b):
		return
	if best_t <= 1.0:
		var point: Vector2 = a + (b - a) * best_t
		pos.x = point.x
		pos.z = point.y
		position = pos
		alive = false
		seen_out = 1
		if struck != null:
			var h: HitInfo = hit.copy()
			h.direction = dir
			if far_from > 0.0 and _flown > far_from:
				h.damage *= far_scale
			h.position = pos
			h.shot = self
			var result: HitInfo.Result = struck.receive_hit(h)
			if on_struck.is_valid():
				on_struck.call(struck, result)
			if alive:
				# Caught and sent on.
				seen_out = 0
				return
			var further: float = TO_THE_BODY if result == HitInfo.Result.HIT else TO_THE_ARMS
			position += (struck.chest() - pos).limit_length(further)
			world.fire_cue(&"impact", pos, element_id, {"move": hit.move_id})
		else:
			var o: CollisionWorld.Obstacle = sweep.get("obstacle")
			if o != null and o.owner is Cover:
				var stone := o.owner as Cover
				if smashes and stone.kind == Cover.Kind.RAISED:
					stone.smash(owner_slot)
				else:
					stone.take_damage(hit.damage, owner_slot)
			world.fire_cue(&"impact_cover", pos, element_id, {"move": hit.move_id})
		_go_off(struck)
		# After the hit itself: a spark damages the stone, then heats it.
		world.ground.shot_ended(_touch, element_id, point, owner_slot)
		return
	pos.x = b.x
	pos.z = b.y
	position = pos
	rotation.y = atan2(-dir.x, -dir.y)
	_drop_cleared(b)
	var stepped: float = a.distance_to(b)
	_flown += stepped
	world.ground.shot_moved(_touch, element_id, b, _flown, stepped, owner_slot)
	ticks_left -= 1
	if ticks_left <= 0:
		alive = false
		seen_out = THINS_OUT if _drawn_as(&"thin_out") != null else 1
		_go_off(null)
		world.ground.shot_ended(_touch, element_id, b, owner_slot)
		world.fire_cue(&"fade", pos, element_id, {"move": hit.move_id})


## It has flown as far as it can and hurts nobody any more: it drifts on a
## little, slower and slower, and is gone.
func see_out() -> void:
	var left: float = float(seen_out) / THINS_OUT
	position += Vector3(dir.x, 0.0, dir.y) * speed * Sim.DT * left * left
	_drawn_as(&"thin_out").call(&"thin_out", 1.0 - left)


## It was a stone standing there until now. The drawing takes over from that
## one.
func torn_from(stood: Cover, glow: float) -> void:
	var drawing: Node = _drawn_as(&"torn_from")
	if drawing == null:
		return
	var tall: float = stood.obstacle.height
	drawing.call(&"torn_from", stood.get_node_or_null(^"Whole"), stood.global_position + Vector3.UP * tall * 0.5,
		stood.global_rotation.y, minf(stood.obstacle.radius, tall * 0.55), glow)


## Its drawing, if that can do `what`.
func _drawn_as(what: StringName) -> Node:
	for child: Node in get_children():
		if child.has_method(what):
			return child
	return null


## Everyone near where it ended is hit too, but for whoever it met.
func _go_off(met: Fighter) -> void:
	if bursts <= 0.0:
		return
	var at := Vector2(pos.x, pos.z)
	world.fire_cue(&"dart_bursts", pos, element_id, {"slot": owner_slot, "facing": dir, "radius": bursts})
	for f: Fighter in world.fighters:
		if f == met or not world.can_hit(owner_slot, f) or f.pos2().distance_to(at) > bursts + Fighter.RADIUS \
				or absf(f.pos.y + Fighter.CHEST - pos.y) > Fighter.HEIGHT:
			continue
		var h: HitInfo = hit.copy()
		h.direction = (f.pos2() - at).normalized() if f.pos2().distance_to(at) > 0.05 else dir
		h.position = f.chest()
		f.receive_hit(h)


## Glance off a stone, wearing it down as it goes. The arena wall stops it.
func _skip(sweep: Dictionary, a: Vector2, b: Vector2) -> bool:
	if skips <= 0 or sweep.get("obstacle") == null:
		return false
	var normal: Vector2 = sweep["normal"]
	if dir.dot(normal) >= 0.0:
		return false
	skips -= 1
	dir = dir.bounce(normal).normalized()
	curve = 0.0
	var point: Vector2 = a + (b - a) * float(sweep["t"]) + normal * 0.02
	pos.x = point.x
	pos.z = point.y
	position = pos
	rotation.y = atan2(-dir.x, -dir.y)
	var stone := (sweep["obstacle"] as CollisionWorld.Obstacle).owner as Cover
	if stone != null:
		stone.take_damage(hit.damage, owner_slot)
	var brushed: Dictionary = _touch.duplicate()
	brushed.erase("leaves")
	world.ground.shot_ended(brushed, element_id, point, owner_slot)
	world.fire_cue(&"skip", pos, element_id, {"move": hit.move_id})
	ticks_left -= 1
	return true


## Remember the cover and the arena edge the shot overlaps as it is thrown.
func _note_grazed() -> void:
	var at := Vector2(pos.x, pos.z)
	_grazed = _touched_from(world.collision, at, radius, pos.y)
	_grazed_edge = at.length() > world.collision.arena_radius - radius - GRAZE_SLACK


## The cover a shot `wide` metres in radius overlaps when thrown at `at`.
static func _touched_from(c: CollisionWorld, at: Vector2, wide: float, y: float) -> Array[CollisionWorld.Obstacle]:
	var out: Array[CollisionWorld.Obstacle] = []
	for o: CollisionWorld.Obstacle in c.obstacles:
		if o.blocks_at(y) and c.touches(o, at, wide + GRAZE_SLACK):
			out.append(o)
	return out


## Whether a shot that wide, thrown straight at chest height, gets from one
## place to another without meeting stone.
static func flies_clear(c: CollisionWorld, from: Vector2, to: Vector2, wide: float) -> bool:
	return c.sweep_circle(from, to, wide, Fighter.CHEST, _touched_from(c, from, wide, Fighter.CHEST),
		minf(wide, CORE_RADIUS), from.length() > c.arena_radius - wide - GRAZE_SLACK).is_empty()


## Once the shot is clear of cover it was thrown beside, that cover stops it
## at its full width again like any other.
func _drop_cleared(at: Vector2) -> void:
	var c: CollisionWorld = world.collision
	var reach: float = radius + GRAZE_SLACK
	for i: int in range(_grazed.size() - 1, -1, -1):
		if not c.touches(_grazed[i], at, reach):
			_grazed.remove_at(i)
	# The wall curves back towards a shot thrown along it, so it has to be
	# well out in the open first.
	if _grazed_edge and at.length() <= c.arena_radius - reach - EDGE_BOW:
		_grazed_edge = false


func state_bytes() -> PackedByteArray:
	var s := StreamPeerBuffer.new()
	for v: float in [pos.x, pos.y, pos.z, dir.x, dir.y]:
		s.put_float(v)
	s.put_u16(ticks_left)
	s.put_8(owner_slot)
	s.put_8(skips)
	s.put_float(curve)
	return s.data_array


static func _ray_circle(a: Vector2, d: Vector2, c: Vector2, r: float) -> float:
	var m: Vector2 = a - c
	var cc: float = m.length_squared() - r * r
	# Touching counts as inside: about a centimetre of slack, so a fighter
	# pressed against a rock is struck when it is sent whichever way rounding
	# fell.
	if cc <= TOUCH:
		return 0.0
	var aa: float = d.length_squared()
	var bb: float = m.dot(d)
	if aa < 0.0000001 or bb >= 0.0:
		return -1.0
	var disc: float = bb * bb - aa * cc
	if disc < 0.0:
		return -1.0
	var t: float = (-bb - sqrt(disc)) / aa
	return t if t <= 1.0 else -1.0


static func _default_visual(def: ElementDef, data: MoveData) -> Node3D:
	var m := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = data.radius
	sphere.height = data.radius * 2.0
	sphere.radial_segments = 12
	sphere.rings = 6
	m.mesh = sphere
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = def.main if def != null else Color.WHITE
	m.material_override = mat
	return m
