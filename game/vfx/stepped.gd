class_name Stepped
extends RefCounted
## The 12-drawings-a-second clock. Anything that should move "on twos" asks
## this for the current drawing number instead of animating every frame.

## Set to a tick count to drive the clock by hand (the move viewer does, so
## it can pause, slow down and step). -1 follows the engine.
static var tick_override: int = -1
## How far the hand-driven clock is from the tick before to this one, 0 to 1.
static var part_override: float = 1.0


static func tick() -> int:
	return tick_override if tick_override >= 0 else Engine.get_physics_frames()


static func drawing() -> int:
	return tick() / Sim.POSE_TICKS


## How far the picture is between the last tick and this one. Bodies move
## smoothly and are shown at exactly this moment; drawn effects are not.
static func part() -> float:
	return part_override if tick_override >= 0 else Engine.get_physics_interpolation_fraction()
