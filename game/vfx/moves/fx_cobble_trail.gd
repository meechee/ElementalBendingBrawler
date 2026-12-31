class_name FxCobbleTrail
extends DrawnFx
## The path of a thrown cobble, left hanging in the air after the stone has
## gone. The throw is over in a fifth of a second, which is quicker than an
## eye can find it from behind the thrower; one dry stroke along its flight
## shows where it went for a few drawings more.

## How far to the side of the true line a cobble starts, and how high its
## flight arcs above that line. See earth_cobble.gd.
const SIDE: float = 0.46
const LOB: float = 0.26
## How far ahead of the true shot the drawn one starts. The shot is born at
## the body and the fist is an arm's length out; the drawing waits for it.
const LEAD: float = 0.62
## Radius of a cobble, for the pieces it breaks into.
const COBBLE: float = 0.19
var element: ElementDef
var seed_value: int = 0
var side: float = -1.0
var reach: float = 2.5
var _stroke: MeshInstance3D


static func make(def: ElementDef, seed_number: int, which_side: float, how_far: float) -> FxCobbleTrail:
	var t := FxCobbleTrail.new()
	t.element = def
	t.seed_value = seed_number
	t.side = which_side
	t.reach = how_far
	return t


## Where a drawn cobble sits relative to the true shot, `u` of the way along
## its reach. +X is the thrower's right, the shot flies towards -Z.
static func offset(u: float, from_side: float) -> Vector3:
	var s: float = clampf(u, 0.0, 1.0)
	return Vector3(from_side * SIDE * (1.0 - s * s), LOB * sin(PI * s), -LEAD * (1.0 - s))


func _build() -> void:
	drawings = 6
	var path := PackedVector3Array()
	# Head first: the end of the flight is where the paint is wettest.
	for i: int in 12:
		var u: float = lerpf(0.78, 0.04, i / 11.0)
		path.append(offset(u, side) + Vector3(0, -0.02, -u * reach))
	_stroke = Paint.node(Paint.through(path, 0.22, Vector3(0.6, 1.0, 0.3)),
		Paint.stroke([EarthFx.DUST_TONES[0], EarthFx.DUST_TONES[1], EarthFx.DUST_TONES[2].lerp(EarthFx.grit()[0], 0.45)] as Array[Color], seed_value,
			{&"dry_from": 0.10, &"ragged": 0.6, &"bristles": 5.0, &"drag": 5.0}))
	add_child(_stroke)


func _draw_age(age: float) -> void:
	_stroke.position.y = 0.02 * age
	(_stroke.material_override as ShaderMaterial).set_shader_parameter(&"wear", Stepped.along([0.02, 0.10, 0.26, 0.45, 0.65, 0.85], age))
