extends TestCase
## A body on its back is twice as long as the circle the rules know it by.
## Thrown against a wall or a stone it comes to rest on this side of it.

const TRADES: Array[StringName] = [&"earth", &"water", &"air", &"fire"]
const PARTS: Array[StringName] = [&"hips", &"chest", &"head", &"foot_l", &"foot_r"]


## Someone with a drawn body, and somebody else to throw them.
func _pair(trade: StringName, at: Vector2, by: Vector2) -> Array:
	var w: SimWorld = make_world()
	var thrower: Fighter = add_fighter(w, &"earth", by, -1, (at - by).normalized())
	var f: Fighter = add_fighter(w, trade, at, -1, (by - at).normalized())
	var rig := FighterRig.new()
	rig.bind(f)
	return [w, thrower, f, rig]


func _throw(p: Array, damage: float, speed: float, lift: float) -> void:
	var hit := HitInfo.new()
	hit.source = p[1].slot
	hit.damage = damage
	hit.knockback = speed
	hit.lift = lift
	hit.hitstun = 26
	hit.direction = (p[2].pos2() - p[1].pos2()).normalized()
	p[2].receive_hit(hit)


## How far the worst of its parts is inside a wall or a stone.
func _inside(w: SimWorld, rig: FighterRig) -> float:
	var worst: float = 0.0
	for part: StringName in PARTS:
		var at: Vector3 = rig.point(part)
		var flat := Vector2(at.x, at.z)
		worst = maxf(worst, flat.length() - w.collision.arena_radius)
		for o: CollisionWorld.Obstacle in w.collision.obstacles:
			if o.blocks_at(at.y):
				worst = maxf(worst, -o.off(flat))
	return worst


func test_nobody_lies_inside_the_wall() -> void:
	for trade: StringName in TRADES:
		for lift: float in [0.0, 7.0]:
			var p: Array = _pair(trade, Vector2(0, 16.6), Vector2(0, 14.8))
			step(p[0], 5)
			_throw(p, 500.0, 12.0, lift)
			var worst: float = 0.0
			var most: float = 0.0
			var was: Vector3 = Vector3.INF
			for i: int in 120:
				step(p[0])
				p[3].advance()
				worst = maxf(worst, _inside(p[0], p[3]))
				if was != Vector3.INF:
					most = maxf(most, p[3].motion.root.origin.distance_to(was))
				was = p[3].motion.root.origin
			var how: String = "%s, thrown %s" % [trade, "high" if lift > 0.0 else "flat"]
			check(worst < 0.10, "%s: never more than a hand in the wall (%.2f m)" % [how, worst])
			check(_inside(p[0], p[3]) < 0.02, "%s: and lying still on this side of it (%.2f m)" % [how, _inside(p[0], p[3])])
			check(most < 0.45, "%s: it is not moved over with a jerk (%.2f m in a tick)" % [how, most])
			p[0].free()


func test_nobody_lies_inside_a_stone() -> void:
	for way: Vector2 in [Vector2(0, -1), Vector2(1, 0), Vector2(-0.6, 0.8)]:
		var p: Array = _pair(&"water", way * 1.8, Vector2.ZERO)
		Cover.spawn_raised(p[0], way * 4.0, 0.8, 1.6, 400.0, 700, p[1].slot)
		step(p[0], 5)
		_throw(p, 500.0, 13.0, 0.0)
		var worst: float = 0.0
		for i: int in 120:
			step(p[0])
			p[3].advance()
			worst = maxf(worst, _inside(p[0], p[3]))
		eq(p[3]._state, &"knockdown", "knocked out")
		check(p[2].pos2().distance_to(way * 4.0) < 1.6, "next to the stone")
		check(worst < 0.10, "never more than a hand in the stone (%.2f m)" % worst)
		check(p[3].motion.aside().length() > 0.3, "because the body was moved over")
		p[0].free()


## Whoever gets up again does so where the rules have them.
func test_they_get_up_in_their_own_place() -> void:
	var p: Array = _pair(&"earth", Vector2(0, 16.2), Vector2(0, 14.4))
	step(p[0], 5)
	_throw(p, 20.0, 12.0, 8.5)
	var lay: bool = false
	var most: float = 0.0
	var last := Vector3.ZERO
	for i: int in 150:
		step(p[0])
		p[3].advance()
		lay = lay or p[3]._state == &"crash"
		most = maxf(most, p[3].motion.aside().distance_to(last))
		last = p[3].motion.aside()
	check(lay, "they landed on their back")
	check(most > 0.0 and most <= RigMotion.OFF_THE_WALL + 0.001, "moved over at most %.2f m in a tick" % most)
	var off: Vector3 = p[3].motion.root.origin - p[2].pos
	check(Vector2(off.x, off.z).length() < 0.03, "up again they stand where the rules have them (%.2f m off)" % Vector2(off.x, off.z).length())


## On open ground nothing of this is felt.
func test_open_ground_is_left_alone() -> void:
	var p: Array = _pair(&"fire", Vector2(0, 2), Vector2.ZERO)
	_throw(p, 500.0, 10.0, 6.0)
	for i: int in 90:
		step(p[0])
		p[3].advance()
		if not check(p[3].motion.aside() == Vector3.ZERO, "not moved over on tick %d" % i):
			break
