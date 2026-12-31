class_name Stepped
extends RefCounted
## The 12-drawings-a-second clock. Anything that should move "on twos" asks
## this for the current drawing number instead of animating every frame.


static func drawing() -> int:
	return Engine.get_physics_frames() / Sim.POSE_TICKS
