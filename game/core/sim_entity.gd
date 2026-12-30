class_name SimEntity
extends Node3D
## Anything besides a fighter that the simulation steps: projectiles, cover.
## Subclasses keep their own state in plain variables and only use the node
## for drawing.

var world: SimWorld
var alive: bool = true
## Removed when a round restarts.
var transient: bool = true


func sim_step() -> void:
	pass


## Called once, the tick the entity leaves the simulation.
func on_removed() -> void:
	pass


## Bytes that describe this entity for state hashes.
func state_bytes() -> PackedByteArray:
	return PackedByteArray()
