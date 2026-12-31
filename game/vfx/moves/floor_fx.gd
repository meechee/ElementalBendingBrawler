class_name FloorFx
extends RefCounted
## What a foot, a slide or a fall throws off the floor. It depends on what
## lies there: dust off sand and stone, spray off wet ground. Stone that is
## broken or driven out of the floor is dust wherever it stands.

## A splash reaches further than dust of the same size.
const SPRAY: float = 0.62
## Spray that goes up on the same beat (ticks) and place (metres, at size 1) as
## the last adds to it instead of doubling it, the way dust does.
const SAME_BEAT: int = 6
const SAME_PLACE: float = 1.5
const BESIDE: float = 0.6

static var _last_at := Vector3.INF
static var _last_tick: int = -1000


static func wet(world: SimWorld, at: Vector3) -> bool:
	return world != null and world.ground.mark_under(Vector2(at.x, at.z), Ground.Kind.WET) != null


static func _spray(at: Vector3, size: float, seed_number: int, way: Vector3 = Vector3.UP) -> FxSplash:
	var big: float = size * SPRAY
	if absi(Stepped.tick() - _last_tick) <= SAME_BEAT and _last_at.distance_to(at) < SAME_PLACE * size:
		big *= BESIDE
	_last_at = at
	_last_tick = Stepped.tick()
	return FxSplash.make(big, seed_number, way)


## Thrown up all round `at`.
static func puff(world: SimWorld, at: Vector3, size: float, seed_number: int) -> Node3D:
	if wet(world, at):
		return _spray(at, size, seed_number)
	return FxDust.make(size, seed_number)


## Thrown one way along the floor.
static func blown(world: SimWorld, at: Vector3, way: Vector3, size: float, seed_number: int) -> Node3D:
	if wet(world, at):
		return _spray(at, size, seed_number, Vector3(way.x, 0.0, way.z).normalized() + Vector3.UP * 0.4)
	return FxDust.blown(way, size, seed_number)


## The ring a landing or a stamp leaves.
static func ring(world: SimWorld, at: Vector3, size: float) -> Node3D:
	if wet(world, at):
		var splash: FxSplash = _spray(at, size, int(absf(at.x) * 131.0 + absf(at.z) * 71.0))
		splash.position = Vector3(at.x, 0.0, at.z)
		return splash
	return DustRing.make(at, size, EarthFx.DUST)
