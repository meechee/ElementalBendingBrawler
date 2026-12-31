extends Node3D
## The Stonewright's light attack: a cobble popped up off the floor by a heel
## tap and sent a short way, with two chips of the same stone tumbling after
## it. Chunky facets, warm grey stone with the trade's green band, moss in
## its dust.
##
## Two things here are the picture and not the rule, so that the throw can
## be seen from behind the thrower. The cobble is drawn larger than the
## move's hit radius. And it is drawn on a lob: up from the floor beside the
## thrower's front foot, over head height, and down onto the line the shot
## really flies, which is straight and chest high.

## Radius of the drawn cobble, in metres.
const SIZE: float = 0.3
## Where the lob starts, beside and below the true line.
const FOOT_SIDE: float = 0.45
const FOOT_DROP: float = 1.05
## How far above the true line the lob climbs at its highest.
const LOB: float = 2.6

var _whole: Node3D
var _stones: Array[Node3D] = []
var _reach: float = 2.5
var _from := Vector3.INF


func setup(def: ElementDef, data: MoveData) -> void:
	_reach = maxf(data.reach, 0.5)
	_whole = Node3D.new()
	add_child(_whole)
	var cobble: Node3D = EarthStone.body(def, SIZE, randi(), Vector3(1, 0.85, 1.1), 0.34, Toon.LINE_FINE)
	_whole.add_child(cobble)
	_stones.append(cobble)
	# Two chips behind it (the shot flies towards -Z), off to either side.
	for i: int in 2:
		var chip: Node3D = EarthStone.body(def, SIZE * (0.55 - i * 0.17), randi(), Vector3(1, 0.9, 1), 0.4,
			Toon.LINE_FINE)
		chip.position = Vector3(0.18 if i == 0 else -0.22, -0.2 - i * 0.18, 0.45 + i * 0.4)
		_whole.add_child(chip)
		_stones.append(chip)
	# Two straight streaks of dust trailing back and down towards where it
	# left the floor, set in a V so they have a shape from any side.
	for side: float in [-1.0, 1.0]:
		var streak := MeshInstance3D.new()
		streak.mesh = Shapes.tongue(1.5, 0.42)
		streak.material_override = Toon.flat(EarthStone.dust(def, 0.9))
		streak.position = Vector3(side * 0.1, -0.05, 0.2)
		streak.rotation = Vector3(-0.45, PI, side * 0.7)
		streak.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_whole.add_child(streak)
	_place(0.0)


## Where the drawn cobble sits relative to the true shot, `u` of the way
## along its reach.
static func lob_offset(u: float) -> Vector3:
	var s: float = clampf(u, 0.0, 1.0)
	var back: float = 1.0 - s
	return Vector3(FOOT_SIDE * back * back, -FOOT_DROP * back * back * back + LOB * s * back, 0.0)


func _place(u: float) -> void:
	_whole.position = lob_offset(u)


func _process(_delta: float) -> void:
	var here: Vector3 = (get_parent() as Node3D).global_position if get_parent() is Node3D else global_position
	if _from == Vector3.INF:
		_from = here
	_place(Vector2(here.x - _from.x, here.z - _from.z).length() / _reach)
	var d: float = Stepped.picture() * 0.6
	for i: int in _stones.size():
		_stones[i].rotation = Vector3(d * (1.1 + i * 0.4), d * 0.5 + i, 0)
