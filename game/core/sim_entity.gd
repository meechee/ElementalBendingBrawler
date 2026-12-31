class_name SimEntity
extends Node3D
## Anything besides a fighter that the simulation steps: projectiles, cover.
## Subclasses keep their own state in plain variables and only use the node
## for drawing.

var world: SimWorld
var alive: bool = true
## Removed when a round restarts.
var transient: bool = true
## How many ticks its node is kept once the rules are done with it. Bodies and
## things are drawn on their way from the last tick to this one, so without at
## least one a thing would be gone before it is seen to arrive.
var seen_out: int = 0


func sim_step() -> void:
	pass


## Called once, the tick the entity leaves the simulation.
func on_removed() -> void:
	pass


## Once a tick while it is only being seen out. Drawing, and nothing else.
func see_out() -> void:
	pass


## Bytes that describe this entity for state hashes.
func state_bytes() -> PackedByteArray:
	return PackedByteArray()
