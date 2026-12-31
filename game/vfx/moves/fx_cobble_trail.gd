class_name FxCobbleTrail
extends DrawnFx
## The path of a thrown cobble, left hanging in the air after the stone has
## gone. The throw is over in a fifth of a second, which is quicker than an
## eye can find it from behind the thrower; a few thin lines along its flight
## show where it went for a few drawings more.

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
	var lines: Array[Dictionary] = []
	for k: int in 4:
		# One down the middle and the others off the stone's edge, each with
		# a stretch of the flight of its own. Head first.
		var a: float = TAU * (k + 0.5 * rnd(seed_value, k)) / 3.0
		var off: Vector3 = Vector3(cos(a), sin(a), 0.0) * COBBLE * 0.85 if k > 0 else Vector3.ZERO
		var from: float = 0.04 + (0.22 * rnd(seed_value, k + 10) if k > 0 else 0.0)
		var to: float = 0.80 - (0.25 * rnd(seed_value, k + 20) if k > 0 else 0.0)
		var path := PackedVector3Array()
		for i: int in 12:
			var u: float = lerpf(to, from, i / 11.0)
			path.append(offset(u, side) + off + Vector3(0, -0.02, -u * reach))
		lines.append({"points": path, "width": 0.09 if k == 0 else 0.020 + 0.025 * rnd(seed_value, k + 30), "shape": Paint.LEAF})
	_stroke = Paint.node(Paint.many(lines), Paint.stroke(EarthFx.DUST_TONES, seed_value, Paint.CLEAN))
	add_child(_stroke)


func _draw_age(age: float) -> void:
	_stroke.position.y = 0.02 * age
	(_stroke.material_override as ShaderMaterial).set_shader_parameter(&"full", Stepped.along([1.0, 0.92, 0.74, 0.52, 0.32, 0.14], age))
