class_name RigStride
extends RefCounted
## How a trade's legs carry it across the floor, as numbers read off at any
## speed. The clips say how the body is held on the move; this says where and
## how often the feet come down. Defaults are the Stonewright's: low, wide,
## flat and heavy, with the feet back on the floor as soon as they can be.

## Metres a second each column below is for.
var speeds := PackedFloat32Array([0.0, 2.0, 5.5, 7.5])
## Metres from one footfall to the next.
var step := PackedFloat32Array([0.40, 0.72, 1.36, 1.74])
## Share of a full stride each foot spends on the floor. Under a half, there
## is a moment with neither of them down: a run.
var down := PackedFloat32Array([0.70, 0.60, 0.40, 0.33])
## Metres each foot lands to its own side of the middle.
var width := PackedFloat32Array([0.24, 0.21, 0.165, 0.14])
## How high a foot is carried forward, metres, and how far the heel kicks up
## behind and pushes off, degrees.
var lift := PackedFloat32Array([0.07, 0.10, 0.18, 0.25])
var kick := PackedFloat32Array([14.0, 24.0, 52.0, 72.0])
var push := PackedFloat32Array([16.0, 30.0, 46.0, 54.0])
## Degrees the toes point outwards.
var toes_out: float = 11.0
## How far in front of the body a foot comes down, as a share of the floor it
## covers while it is down. Half would brake as much as it pushes.
var reach: float = 0.45


func at(table: PackedFloat32Array, speed: float) -> float:
	for i: int in range(1, speeds.size()):
		if speed <= speeds[i]:
			return lerpf(table[i - 1], table[i], clampf((speed - speeds[i - 1]) / (speeds[i] - speeds[i - 1]), 0.0, 1.0))
	return table[-1]
