class_name Stepped
extends RefCounted
## The 12-drawings-a-second clock. Anything that should move "on twos" asks
## this for the current drawing number instead of animating every frame.

## Set to a tick count to drive the clock by hand (the move viewer does, so
## it can pause, slow down and step). -1 follows the engine.
static var tick_override: int = -1


static func tick() -> int:
	return tick_override if tick_override >= 0 else Engine.get_physics_frames()


static func drawing() -> int:
	return tick() / Sim.POSE_TICKS
