class_name Arena
extends Node3D
## Base for arenas. An arena registers its cover with the SimWorld (that is
## the gameplay part) and builds its own drawing (that is the art part).

var radius: float = 18.0
## How far past the wall a camera may back (see CollisionWorld.camera_room).
var camera_room: float = 0.0
var world: SimWorld


## Register cover and build visuals. `with_visuals` false skips all drawing,
## for tests and bot soaks.
func build(sim_world: SimWorld, with_visuals: bool = true) -> void:
	world = sim_world
	world.collision.arena_radius = radius
	world.collision.camera_room = camera_room
	_build_cover(with_visuals)
	if with_visuals:
		_build_scenery()


## Where `count` fighters start: [{position: Vector2, facing: Vector2}].
func spawn_points(_count: int) -> Array[Dictionary]:
	return []


func _build_cover(_with_visuals: bool) -> void:
	pass


func _build_scenery() -> void:
	pass


## Add a round piece of cover. Returns the Cover so the caller can dress it.
func add_round_cover(kind: Cover.Kind, center: Vector2, cover_radius: float, height: float,
		toughness: float = 0.0, cracks_at: float = 0.0, respawn_ticks: int = 0) -> Cover:
	var c := Cover.new()
	c.configure(kind, toughness, cracks_at)
	c.respawn_ticks = respawn_ticks
	c.position = Vector3(center.x, 0.0, center.y)
	c.obstacle = world.collision.add_circle(center, cover_radius, height, c)
	world.spawn(c)
	return c


func add_box_cover(kind: Cover.Kind, center: Vector2, half_extents: Vector2, turn: float,
		height: float, toughness: float = 0.0, cracks_at: float = 0.0) -> Cover:
	var c := Cover.new()
	c.configure(kind, toughness, cracks_at)
	c.position = Vector3(center.x, 0.0, center.y)
	c.rotation.y = -turn
	c.obstacle = world.collision.add_box(center, half_extents, turn, height, c)
	world.spawn(c)
	return c
