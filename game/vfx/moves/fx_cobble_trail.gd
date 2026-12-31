class_name FxCobbleTrail
extends FxWake
## The wake of a thrown cobble. The throw is over in a fifth of a second, which
## is quicker than an eye can find it from behind the thrower; this shows where
## it went for a few drawings more. The stone lays it (see earth_cobble.gd).

## How far to the side of the true line a cobble starts, and how high its
## flight arcs above that line.
const SIDE: float = 0.46
const LOB: float = 0.26
## How far ahead of the true shot the drawn one starts, and how far below it.
## The shot is born at the body, at a standing fighter's chest; the palm is an
## arm's length out and comes from a deep bow stance. The cobble waits for it
## there: in front of the face and lower, never beside it.
const LEAD: float = 0.78
const LOW: float = 0.18
## Radius of a cobble, for the pieces it breaks into, and how much smaller each
## is when two go at once.
const COBBLE: float = 0.19
const PAIR: float = 0.86
## A puff of dust stays behind every so many metres.
const PUFFS: float = 0.95

var side: float = -1.0


## Dust for a cobble that leaves on this side of the thrower and may fly
## `how_far`. It goes where the throw begins, -Z the way it flies.
static func make(seed_number: int, which_side: float, how_far: float) -> FxCobbleTrail:
	var t := FxCobbleTrail.new()
	t.seed_value = seed_number
	t.side = which_side
	t.reach = how_far
	t.puffs = PUFFS
	return t


## Where a drawn cobble sits relative to the true shot, `u` of the way along
## its reach. +X is the thrower's right, the shot flies towards -Z.
static func offset(u: float, from_side: float) -> Vector3:
	var s: float = clampf(u, 0.0, 1.0)
	var left: float = 1.0 - s
	return Vector3(from_side * SIDE * (1.0 - s * s), LOB * sin(PI * s) - LOW * pow(left, 4.0), -LEAD * pow(left, 3.0))


func _way(s: float) -> Vector3:
	return offset(s / reach, side) + Vector3(0, 0, -s)


func _beside(i: int, old: float) -> Vector3:
	var turn: float = i * 2.4 + rnd(seed_value, 7) * TAU
	var out: float = COBBLE * (0.30 + 0.65 * rnd(seed_value, i + 200)) + SPREADS * old
	return Vector3(cos(turn) * out, sin(turn) * out, 0.0)
