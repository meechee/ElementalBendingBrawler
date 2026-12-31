class_name Stepped
extends RefCounted
## The clock drawn things keep. Effects are measured in drawings of
## Sim.POSE_TICKS, twelve a second, and are shown wherever they are between
## two of those at the very moment a frame is shown, like the bodies they are
## thrown by. Nothing here depends on how many frames there are.

## How many ticks a flicker holds: twenty beats a second (see picture()).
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


## How far the picture is between the last tick and this one.
static func part() -> float:
	return part_override if tick_override >= 0 else Engine.get_physics_interpolation_fraction()


## The moment that is on show, in ticks: the one the bodies are drawn at.
static func moment() -> float:
	return tick() - 1.0 + part()


## Ticks since `born` as shown now, for things that turn. Held at 0 until the
## bodies have got there too; negative when the clock was turned back past it.
static func since(born: float) -> float:
	var gone: float = tick() - born
	return gone if gone < 0.0 else maxf(gone - 1.0 + part(), 0.0)


## Drawings since `born` (a tick), as shown now. Negative when the clock was
## turned back past it.
static func age(born: float) -> float:
	return since(born) / Sim.POSE_TICKS


## Beats of twenty a second gone by, and how far it is into this one: for
## things that sway or turn for ever. As a seed it would only be noise.
static func picture() -> float:
	return moment() / FX_TICKS


## How many ticks a flash gains on the world in `delta` seconds: at a knockout
## the world is slowed down a great deal, a flash only to FLASH_PACE.
static func gained(delta: float) -> float:
	return 0.0 if tick_override >= 0 else maxf(FLASH_PACE * Sim.TICK_RATE - Engine.physics_ticks_per_second, 0.0) * delta


## The value `at` drawings into a list with one entry a drawing. It runs
## through all of them without a corner, and never past one it is on its way
## to: what overshoots does so because the list says so.
static func along(values: Array, at: float) -> float:
	var last: int = values.size() - 1
	if at <= 0.0 or last <= 0:
		return values[0]
	if at >= last:
		return values[last]
	var i: int = int(at)
	var a: float = values[i]
	var b: float = values[i + 1]
	var goes: float = b - a
	if goes == 0.0:
		return a
	var u: float = at - i
	var into: float = _through(a - values[i - 1], goes) if i > 0 else goes
	var out: float = _through(goes, values[i + 2] - b) if i + 1 < last else goes
	var left: float = 1.0 - u
	return a + goes * u * u * (3.0 - 2.0 * u) + u * left * (into * left - out * u)


## How steeply to pass a value that is reached at one rate and left at another.
static func _through(before: float, after: float) -> float:
	return 2.0 * before * after / (before + after) if before * after > 0.0 else 0.0
