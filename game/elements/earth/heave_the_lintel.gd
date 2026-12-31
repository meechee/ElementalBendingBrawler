extends MoveBehaviour
## Heave the Lintel, simple version. A stone slab erupts a short way ahead.
## Whoever stands there is launched, and the slab stays as low cover until it
## crumbles. The slab is the hitbox: the Stonewright never touches the target.
##
## params: slab_height. How tough it is and how long it stands are the same
## for all raised stone and live in GroundRules.

var slab: Cover


func on_tick() -> void:
	if t != data.startup:
		return
	var w: SimWorld = fighter.world
	var element_id: StringName = fighter.element.id
	var at: Vector2 = fighter.pos2() + fighter.facing * data.reach
	var limit: float = w.collision.arena_radius - data.radius
	if at.length() > limit:
		at = at.normalized() * limit
	w.fire_cue(&"stomp", Vector3(at.x, 0, at.y), element_id)
	w.ground.strike(fighter, data)
	# It breaks up stone already standing there as well.
	for c: Cover in w.covers():
		if c.is_solid() and w.collision.touches(c.obstacle, at, data.radius):
			c.take_damage(data.damage, fighter.slot)
	for target: Fighter in w.fighters:
		if not w.can_hit(fighter.slot, target) or not target.is_grounded():
			continue
		if target.pos2().distance_to(at) > data.radius + Fighter.RADIUS:
			continue
		var away: Vector2 = target.pos2() - fighter.pos2()
		var hit: HitInfo = HitInfo.from_move(data, fighter, away if away.length() > 0.05 else fighter.facing)
		hit.position = target.chest()
		if target.receive_hit(hit) != HitInfo.Result.IGNORED:
			fighter.add_hit_pause(data.hit_pause)
	# The slab needs clear ground. Against a pillar or a wall the heave still
	# hits, and nothing is left standing.
	var half: Vector2 = w.ground.rules.slab_size * 0.5
	var across: Vector2 = fighter.facing.orthogonal()
	for along: float in [-1.0, 0.0, 1.0]:
		var spot: Vector2 = at + across * along * (half.x - half.y)
		if spot.length() > w.collision.arena_radius - half.y or w.collision.obstacle_at(spot, half.y, 0.0) != null:
			slab = null
			return
	slab = Cover.spawn_raised(w, at, data.radius,
		maxf(float(data.params["slab_height"]), w.ground.rules.stone_least_height),
		w.ground.rules.stone_durability, w.ground.rules.stone_ticks, fighter.slot, half, across.angle())
	slab.rotation.y = atan2(-fighter.facing.x, -fighter.facing.y)
	var visual: Node3D = data.effect.new()
	visual.name = "Whole"
	visual.call(&"setup", fighter.element, data)
	visual.call(&"rise")
	slab.add_child(visual)
	w.fire_cue(&"rock_raised", slab.position, element_id)


func reset() -> void:
	super()
	slab = null
