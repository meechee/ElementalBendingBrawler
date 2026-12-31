class_name CollisionWorld
extends RefCounted
## Gameplay collision, written by hand so every machine agrees. The arena is
## a circle; cover is circles and rotated boxes standing on the floor, each
## with a height. Fighters and projectiles are circles on the ground plane
## with a height above it. No physics engine is involved.

enum Shape { CIRCLE, BOX }


class Obstacle extends RefCounted:
	var shape: Shape = Shape.CIRCLE
	var center: Vector2 = Vector2.ZERO
	var radius: float = 1.0
	var half_extents: Vector2 = Vector2.ONE
	var rotation: float = 0.0
	var height: float = 2.0
	var enabled: bool = true
	## The Cover (or anything else) this obstacle stands for. May be null.
	var owner: Object = null

	func to_local(p: Vector2) -> Vector2:
		return (p - center).rotated(-rotation)

	func to_world(p: Vector2) -> Vector2:
		return p.rotated(rotation) + center

	func blocks_at(y: float) -> bool:
		return enabled and y < height

	## How far `p` is from its side, metres. Below 0 inside it.
	func off(p: Vector2) -> float:
		if shape == Shape.CIRCLE:
			return p.distance_to(center) - radius
		var past: Vector2 = to_local(p).abs() - half_extents
		return past.max(Vector2.ZERO).length() + minf(maxf(past.x, past.y), 0.0)


var arena_radius: float = 18.0
## How far past the wall a player's camera may back, in metres. Above 0 only
## where the drawing makes room for it. Nothing in the fight uses this.
var camera_room: float = 0.0
var obstacles: Array[Obstacle] = []


func add_circle(center: Vector2, radius: float, height: float, owner: Object = null) -> Obstacle:
	var o := Obstacle.new()
	o.shape = Shape.CIRCLE
	o.center = center
	o.radius = radius
	o.height = height
	o.owner = owner
	obstacles.append(o)
	return o


func add_box(center: Vector2, half_extents: Vector2, rotation: float, height: float,
		owner: Object = null) -> Obstacle:
	var o := Obstacle.new()
	o.shape = Shape.BOX
	o.center = center
	o.half_extents = half_extents
	o.rotation = rotation
	o.height = height
	o.owner = owner
	obstacles.append(o)
	return o


func remove(o: Obstacle) -> void:
	obstacles.erase(o)


## Push a circle out of every obstacle it overlaps and back inside the arena.
## Obstacles in `through` do not count.
func resolve_circle(p: Vector2, r: float, y: float, through: Array[Obstacle] = []) -> Vector2:
	for _pass: int in 4:
		var moved := false
		for o: Obstacle in obstacles:
			if not o.blocks_at(y) or through.has(o):
				continue
			var fixed: Vector2 = _push_out(o, p, r)
			if fixed != p:
				p = fixed
				moved = true
		var limit: float = arena_radius - r
		if p.length_squared() > limit * limit:
			p = p.normalized() * limit
			moved = true
		if not moved:
			break
	return p


## Move a circle by `delta`, sliding along whatever it meets.
func move_circle(p: Vector2, delta: Vector2, r: float, y: float, through: Array[Obstacle] = []) -> Vector2:
	var dist: float = delta.length()
	if dist <= 0.000001:
		return resolve_circle(p, r, y, through)
	var steps: int = maxi(1, ceili(dist / (r * 0.5)))
	var step: Vector2 = delta / steps
	for _i: int in steps:
		p = resolve_circle(p + step, r, y, through)
	return p


## First thing a moving circle touches between `a` and `b`. Returns an empty
## dictionary for a clear path, otherwise {t, point, normal, obstacle, wall}
## where t runs 0 to 1 along the path and `wall` is true for the arena edge.
##
## `grazed` is for a shot thrown from beside cover: against those obstacles
## (and the arena edge, with `grazed_edge`) the circle counts as only `core`
## wide, so brushing them does not stop it and its centre still cannot pass
## through them.
func sweep_circle(a: Vector2, b: Vector2, r: float, y: float, grazed: Array[Obstacle] = [],
		core: float = 0.0, grazed_edge: bool = false) -> Dictionary:
	var best: Dictionary = {}
	var best_t: float = 2.0
	var d: Vector2 = b - a
	for o: Obstacle in obstacles:
		if not o.blocks_at(y):
			continue
		var hit: Dictionary = _sweep_one(o, a, d, core if grazed.has(o) else r)
		if not hit.is_empty() and float(hit["t"]) < best_t:
			best_t = hit["t"]
			best = hit
			best["obstacle"] = o
			best["wall"] = false
	var limit: float = arena_radius - (core if grazed_edge else r)
	var wall_t: float = exit_circle(a, d, limit)
	if wall_t <= 1.0 and wall_t < best_t:
		var point: Vector2 = a + d * wall_t
		best = {"t": wall_t, "point": point, "normal": -point.normalized(),
			"obstacle": null, "wall": true}
	return best


## Every obstacle a moving circle would meet between two points, whatever
## its height: [fraction along the path, obstacle], in no particular order.
## For the camera, which may pass over low cover.
func sweep_all(a: Vector2, b: Vector2, r: float) -> Array[Array]:
	var out: Array[Array] = []
	var d: Vector2 = b - a
	for o: Obstacle in obstacles:
		if not o.enabled:
			continue
		var hit: Dictionary = _sweep_one(o, a, d, r)
		if not hit.is_empty():
			out.append([float(hit["t"]), o])
	return out


## True when nothing at height `y` stands between two points.
func segment_clear(a: Vector2, b: Vector2, y: float) -> bool:
	var d: Vector2 = b - a
	for o: Obstacle in obstacles:
		if o.blocks_at(y) and not _sweep_one(o, a, d, 0.0).is_empty():
			return false
	return true


## True when a sweep of a circle of radius `r` starting at `p` would count
## as already inside this obstacle. It asks the sweep itself, so the two can
## never disagree about a box's corners.
func touches(o: Obstacle, p: Vector2, r: float) -> bool:
	return not _sweep_one(o, p, Vector2.ZERO, r).is_empty()


func obstacle_at(p: Vector2, r: float, y: float) -> Obstacle:
	for o: Obstacle in obstacles:
		if o.blocks_at(y) and _push_out(o, p, r) != p:
			return o
	return null


func _push_out(o: Obstacle, p: Vector2, r: float) -> Vector2:
	if o.shape == Shape.CIRCLE:
		var off: Vector2 = p - o.center
		var min_d: float = o.radius + r
		var d2: float = off.length_squared()
		if d2 >= min_d * min_d:
			return p
		if d2 < 0.0000001:
			return o.center + Vector2(min_d, 0)
		return o.center + off / sqrt(d2) * min_d
	var l: Vector2 = o.to_local(p)
	var h: Vector2 = o.half_extents
	var c: Vector2 = Vector2(clampf(l.x, -h.x, h.x), clampf(l.y, -h.y, h.y))
	var diff: Vector2 = l - c
	var dist2: float = diff.length_squared()
	if dist2 >= r * r:
		return p
	if dist2 > 0.0000001:
		return o.to_world(c + diff / sqrt(dist2) * r)
	# Centre is inside the box: leave by the nearest face.
	var dx: float = h.x - absf(l.x)
	var dy: float = h.y - absf(l.y)
	if dx < dy:
		l.x = (h.x + r) * (1.0 if l.x >= 0.0 else -1.0)
	else:
		l.y = (h.y + r) * (1.0 if l.y >= 0.0 else -1.0)
	return o.to_world(l)


func _sweep_one(o: Obstacle, a: Vector2, d: Vector2, r: float) -> Dictionary:
	if o.shape == Shape.CIRCLE:
		var rr: float = o.radius + r
		var m: Vector2 = a - o.center
		var c: float = m.length_squared() - rr * rr
		if c <= 0.0:
			var n0: Vector2 = m.normalized() if m.length_squared() > 0.0000001 else Vector2.RIGHT
			return {"t": 0.0, "point": a, "normal": n0}
		var aa: float = d.length_squared()
		if aa < 0.0000001:
			return {}
		var bb: float = m.dot(d)
		if bb >= 0.0:
			return {}
		var disc: float = bb * bb - aa * c
		if disc < 0.0:
			return {}
		var t: float = (-bb - sqrt(disc)) / aa
		if t > 1.0:
			return {}
		var point: Vector2 = a + d * t
		return {"t": t, "point": point, "normal": (point - o.center).normalized()}
	# Box: ray against the box grown by r, in the box's own frame.
	var la: Vector2 = o.to_local(a)
	var ld: Vector2 = d.rotated(-o.rotation)
	var h: Vector2 = o.half_extents + Vector2(r, r)
	var t_enter: float = -INF
	var t_exit: float = INF
	var normal := Vector2.ZERO
	for axis: int in 2:
		var origin: float = la[axis]
		var dir: float = ld[axis]
		if absf(dir) < 0.0000001:
			if absf(origin) > h[axis]:
				return {}
			continue
		var t1: float = (-h[axis] - origin) / dir
		var t2: float = (h[axis] - origin) / dir
		var n := Vector2.ZERO
		n[axis] = -1.0 if dir > 0.0 else 1.0
		if t1 > t2:
			var tmp: float = t1
			t1 = t2
			t2 = tmp
		if t1 > t_enter:
			t_enter = t1
			normal = n
		t_exit = minf(t_exit, t2)
	if t_enter > t_exit or t_exit < 0.0 or t_enter > 1.0:
		return {}
	if t_enter < 0.0:
		return {"t": 0.0, "point": a, "normal": (a - o.center).normalized()}
	return {"t": t_enter, "point": a + d * t_enter, "normal": normal.rotated(o.rotation)}


## Where a ray starting inside a circle of radius `limit` leaves it (t > 1 if
## it does not within the segment).
static func exit_circle(a: Vector2, d: Vector2, limit: float) -> float:
	var aa: float = d.length_squared()
	if aa < 0.0000001:
		return 2.0
	if a.length_squared() >= limit * limit:
		return 0.0 if a.dot(d) > 0.0 else 2.0
	var bb: float = a.dot(d)
	var c: float = a.length_squared() - limit * limit
	var disc: float = bb * bb - aa * c
	return (-bb + sqrt(maxf(disc, 0.0))) / aa
