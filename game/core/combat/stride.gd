class_name Stride
extends RefCounted
## How a burst of movement is spread over its ticks: up to speed in two or
## three of them, fastest early, and slower towards the end, so that a body
## neither starts nor stops between one picture and the next. However it is
## spread, the way and the time are those of the move.

## The share of full speed on the first ticks, and on the last.
const SETS_OFF: Array[float] = [0.42, 0.80, 0.96]
const COMES_IN: float = 0.80


## The share of the whole way that tick `i` of `count` covers. `burst` is how
## much faster it is early on than on average, and slower late.
static func share(i: int, count: int, burst: float) -> float:
	return _pace(i, count, burst) / _rest(0, count, burst)


## The share of the way that is still to go.
static func of_the_rest(i: int, count: int, burst: float) -> float:
	return 1.0 if i >= count - 1 else _pace(i, count, burst) / _rest(i, count, burst)


static func _rest(from: int, count: int, burst: float) -> float:
	var sum: float = 0.0
	for k: int in range(from, count):
		sum += _pace(k, count, burst)
	return sum


static func _pace(i: int, count: int, burst: float) -> float:
	var out: float = 1.0 + burst * (1.0 - 2.0 * float(i) / maxi(count - 1, 1))
	# A very short one has no time for a run in.
	if count >= 5:
		out *= SETS_OFF[i] if i < SETS_OFF.size() else 1.0
		out *= COMES_IN if i == count - 1 else 1.0
	return out
