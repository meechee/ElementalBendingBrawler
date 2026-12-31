extends ProjectileMove
## Bent Reed: a wide crescent that need not fly straight. Leaning on the stick
## sends it out on that side and it comes back in to where the aim is, so it
## arrives from the side. Thrown with no lean it goes straight, unless stone
## is in the way: then it finds a way round by itself.
##
## params:
##   bend_degrees (float): how far off the aim it sets out, at the most
##   ahead (float): metres off it comes back to the aim, with nobody there

## Somebody this near the aim is who it comes back to, in degrees.
const WITHIN: float = 15.0
## Nearer than this there is no room for the whole bend.
const ROOM: float = 5.0
## Pieces a bend is looked along in, to see whether stone is in its way.
const LOOKS: int = 6


func on_tick() -> void:
	if t != data.startup:
		return
	var them: Fighter = fighter.in_front(data.reach, WITHIN)
	var from: Vector2 = fighter.pos2()
	var to: Vector2 = them.pos2() if them != null else from + fighter.facing * float(data.params["ahead"])
	var lean: float = -fighter.facing.orthogonal().dot(fighter.input.move)
	var most: float = deg_to_rad(float(data.params["bend_degrees"])) * clampf(from.distance_to(to) / ROOM, 0.2, 1.0)
	var off: float = 0.0
	if absf(lean) > 0.3:
		off = most * signf(lean)
	elif not Projectile.flies_clear(fighter.world.collision, from, to, data.radius):
		for tried: float in [most * 0.5, -most * 0.5, most, -most]:
			if _goes_through(from, to, tried):
				off = tried
				break
	var flat: float = maxf(from.distance_to(to), 0.5)
	var bend: float = -2.0 * sin(off) * data.speed * Sim.DT / flat
	var shot: Projectile = Projectile.launch(fighter, data, from, (to - from).rotated(off), bend)
	if off != 0.0:
		shot.bends_for = roundi(-2.0 * off / bend)
	released(shot)


## Whether one that sets out `off` radians from the straight line gets
## there without meeting stone.
func _goes_through(from: Vector2, to: Vector2, off: float) -> bool:
	var at: Vector2 = from
	for i: int in LOOKS:
		var next: Vector2 = on_the_way(from, to, off, float(i + 1) / LOOKS)
		if not fighter.world.collision.sweep_circle(at, next, data.radius + 0.05, Fighter.CHEST).is_empty():
			return false
		at = next
	return true


## Where it is when `share` of the bend is behind it: a piece of a circle.
static func on_the_way(from: Vector2, to: Vector2, off: float, share: float) -> Vector2:
	if absf(off) < 0.01:
		return from.lerp(to, share)
	var chord: Vector2 = to - from
	return from + chord.rotated(off * (1.0 - share)) * sin(off * share) / sin(off)
