class_name FloorFx
extends RefCounted
## What a foot, a slide or a fall throws off the floor. It depends on what
## lies there: dust off sand and stone, spray off wet ground. Stone that is
## broken or driven out of the floor is dust wherever it stands.

## A splash reaches further than dust of the same size.
const SPRAY: float = 0.62


static func wet(world: SimWorld, at: Vector3) -> bool:
	return world != null and world.ground.mark_under(Vector2(at.x, at.z), Ground.Kind.WET) != null


## Thrown up all round `at`.
static func puff(world: SimWorld, at: Vector3, size: float, seed_number: int) -> Node3D:
	if wet(world, at):
		return FxSplash.make(size * SPRAY, seed_number)
	return FxDust.make(size, seed_number)


## Thrown one way along the floor.
static func blown(world: SimWorld, at: Vector3, way: Vector3, size: float, seed_number: int) -> Node3D:
	if wet(world, at):
		return FxSplash.make(size * SPRAY, seed_number, Vector3(way.x, 0.0, way.z).normalized() + Vector3.UP * 0.4)
	return FxDust.blown(way, size, seed_number)


## The ring a landing or a stamp leaves.
static func ring(world: SimWorld, at: Vector3, size: float) -> Node3D:
	if wet(world, at):
		var splash: FxSplash = FxSplash.make(size * SPRAY, int(absf(at.x) * 131.0 + absf(at.z) * 71.0))
		splash.position = Vector3(at.x, 0.0, at.z)
		return splash
	return DustRing.make(at, size, EarthFx.DUST)
