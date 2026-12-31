class_name Stepped
extends RefCounted
## The clock drawn things keep. Effects are measured in drawings of
## Sim.POSE_TICKS, twelve a second, and shown at twenty a second: every
## FX_TICKS the picture changes, to wherever it is by then between one of
## those drawings and the next. Bodies are smoother still (see part()), and so
## is stone (see flow()): only what is painted comes in pictures.

const FX_TICKS: int = 3
## The marks of a blow are over in a third of a second, and in slow motion they
## keep at least this share of that pace. Otherwise they stand in front of the
## beaten fighter all through the one moment everybody is looking at.
const FLASH_PACE: float = 0.5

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


## Drawings since `born` (a tick), as shown now: 0, 0.6, 1.2 and so on.
## Every effect counts from its own first tick, so its first drawing is
## always held in full. Negative when the clock was turned back past it.
static func age(born: int) -> float:
	return floorf(float(tick() - born) / FX_TICKS) * FX_TICKS / Sim.POSE_TICKS


## Drawings since `born` to this very moment, for what is solid. A stone that
## moved in pictures beside bodies that do not would look like a fault.
static func flow(born: int) -> float:
	return (tick() - born - 1.0 + part()) / Sim.POSE_TICKS


## Which picture of the twenty a second is up, for things that only flicker.
static func picture() -> int:
	return tick() / FX_TICKS


## How many ticks a flash gains on the world in `delta` seconds: at a knockout
## the world is slowed down a great deal, a flash only to FLASH_PACE.
static func gained(delta: float) -> float:
	return 0.0 if tick_override >= 0 else maxf(FLASH_PACE * Sim.TICK_RATE - Engine.physics_ticks_per_second, 0.0) * delta


## The value `at` drawings into a list with one entry a drawing.
static func along(values: Array, at: float) -> float:
	var last: int = values.size() - 1
	if at <= 0.0 or last <= 0:
		return values[0]
	if at >= last:
		return values[last]
	return lerpf(values[int(at)], values[int(at) + 1], at - floorf(at))


## The same list as a curve without corners, for what is solid.
static func curve(values: Array, at: float) -> float:
	var last: int = values.size() - 1
	if at <= 0.0 or last <= 0:
		return values[0]
	if at >= last:
		return values[last]
	var i: int = int(at)
	return cubic_interpolate(values[i], values[i + 1], values[maxi(i - 1, 0)], values[mini(i + 2, last)], at - i)
