extends MoveBehaviour
## Quarry Day, the Stonewright's signature. Two stamps, then both fists go
## into the floor and three rings of stone pillars come up, each further out
## than the last. A ring launches whoever stands on the ground it breaks; a
## fighter is caught by one ring at most. Some of the outer ring's pillars
## stay standing as cover.
##
## The stone is the hitbox, so cover between the two fighters does not help:
## it comes up underneath. Being off the ground does.
##
## params:
##   rings (Array of float): radius of each ring, metres
##   ring_gap (int): ticks between rings
##   band (float): how far past a ring's radius its hit reaches
##   pillars (Array of int): pillars drawn in each ring
##   heights (Array of float): pillar height in each ring
##   standing (int): how many of the last ring stay as cover
##   standing_lifetime (int, ticks), standing_toughness (float)
##   stamps (Array of int): ticks of the stamps, for dust and sound: the
##       same ones the clip in earth_clips.gd has its feet come down on

var _hit: Array[int] = []
var _ring: int = 0


func begin(inp: InputRecord) -> void:
	super(inp)
	_hit.clear()
	_ring = 0


func on_tick() -> void:
	var w: SimWorld = fighter.world
	var element_id: StringName = fighter.element.id
	for stamp: int in data.params.get("stamps", []):
		if t == stamp:
			w.fire_cue(&"stomp", fighter.pos, element_id)
	var rings: Array = data.params["rings"]
	if _ring < rings.size() and t == data.startup + _ring * int(data.params["ring_gap"]):
		_raise(_ring)
		_ring += 1


func reset() -> void:
	super()
	_hit.clear()
	_ring = 0


## 0 gather while the stamps fall, 1 strike while the rings rise, 2 settle.
func phase() -> int:
	if t < data.startup:
		return 0
	return 1 if t < data.startup + data.active else 2


func _raise(k: int) -> void:
	var w: SimWorld = fighter.world
	var rings: Array = data.params["rings"]
	var band: float = float(data.params["band"])
	var radius: float = float(rings[k])
	var inner: float = 0.0 if k == 0 else float(rings[k - 1]) + band
	var outer: float = radius + band
	var centre: Vector2 = fighter.pos2()
	for target: Fighter in w.fighters:
		if not w.can_hit(fighter.slot, target) or _hit.has(target.slot) or not target.is_grounded():
			continue
		var off: Vector2 = target.pos2() - centre
		var dist: float = off.length()
		if dist > outer + Fighter.RADIUS or (k > 0 and dist <= inner):
			continue
		var hit: HitInfo = HitInfo.from_move(data, fighter, off if dist > 0.05 else fighter.facing)
		hit.position = target.chest()
		_hit.append(target.slot)
		if target.receive_hit(hit) != HitInfo.Result.IGNORED:
			fighter.add_hit_pause(data.hit_pause)

	# Where the pillars come up. The effects draw them all; the simulation
	# only keeps the few that stay as cover.
	var count: int = int((data.params["pillars"] as Array)[k])
	var height: float = float((data.params["heights"] as Array)[k])
	var turn: float = atan2(fighter.facing.y, fighter.facing.x) + (PI / count if k % 2 == 1 else 0.0)
	var spots := PackedVector2Array()
	for i: int in count:
		var a: float = turn + TAU * i / count
		var p: Vector2 = centre + Vector2(cos(a), sin(a)) * radius
		if p.length() <= w.collision.arena_radius - data.radius:
			spots.append(p)
	var kept := PackedVector2Array()
	if k == rings.size() - 1:
		var standing: int = int(data.params.get("standing", 0))
		var every: int = maxi(1, count / maxi(standing, 1))
		for i: int in spots.size():
			if kept.size() >= standing or i % every != 0:
				continue
			if w.collision.obstacle_at(spots[i], data.radius, 0.0) != null:
				continue
			var cover: Cover = Cover.spawn_raised(w, spots[i], data.radius, height,
				float(data.params["standing_toughness"]), int(data.params["standing_lifetime"]), fighter.slot)
			cover.rooted = true
			var visual: Node3D = data.effect.new()
			visual.name = "Whole"
			visual.call(&"setup", fighter.element, data)
			visual.call(&"rise", height)
			cover.add_child(visual)
			kept.append(spots[i])
	var loose := PackedVector2Array()
	for p: Vector2 in spots:
		if not kept.has(p):
			loose.append(p)
	w.fire_cue(&"quarry_ring", fighter.pos, fighter.element.id, {
		"slot": fighter.slot, "data": data, "ring": k, "radius": radius, "height": height, "spots": loose,
	})
