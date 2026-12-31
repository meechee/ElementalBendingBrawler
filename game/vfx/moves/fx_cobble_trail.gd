class_name FxCobbleTrail
extends DrawnFx
## The path of a thrown cobble, left hanging in the air after the stone has
## gone. The throw is over in a fifth of a second, which is quicker than an
## eye can find it from behind the thrower; the puffs of grit it shed show
## where it went for a few drawings more.

## How far to the side of the true line a cobble starts, and how high its
## flight arcs above that line. See earth_cobble.gd.
const SIDE: float = 0.46
const LOB: float = 0.22
## Where along the flight each puff hangs, and the drawing it appears on.
const SPOTS: Array[float] = [0.10, 0.27, 0.45, 0.62]
const SHOWS: Array[int] = [0, 0, 1, 1]
## Size of a puff on each drawing since it appeared.
const BOIL: Array[float] = [0.75, 1.0, 0.72, 0.4]

var element: ElementDef
var seed_value: int = 0
var side: float = -1.0
var reach: float = 2.5
var _puffs: Array[MeshInstance3D] = []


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
	return Vector3(from_side * SIDE * (1.0 - s * s), LOB * sin(PI * s), 0.0)


func _build() -> void:
	drawings = 5
	for i: int in SPOTS.size():
		# The first two carry the trade's moss, the later ones are plain dust.
		var fill: Color = EarthFx.DUST if i % 2 == 1 or element == null else EarthFx.DUST.lerp(element.accent, 0.45)
		for colour: Color in [Color(fill.darkened(0.2), 1.0), fill]:
			var mi: MeshInstance3D = flat(null, colour)
			var m: StandardMaterial3D = mi.material_override
			m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
			m.billboard_keep_scale = true
			_puffs.append(mi)


func _draw_age(age: int) -> void:
	for i: int in SPOTS.size():
		var since: int = age - SHOWS[i]
		var seen: bool = since >= 0 and since < BOIL.size()
		var at: Vector3 = offset(SPOTS[i], side) + Vector3(0, 0.03 * maxi(since, 0) - 0.05, -SPOTS[i] * reach)
		for k: int in 2:
			var mi: MeshInstance3D = _puffs[i * 2 + k]
			mi.visible = seen
			if not seen:
				continue
			mi.mesh = FxShapes.puff(seed_value + i * 17 + age * 101, 4, 0.32)
			mi.position = at + Vector3(0, -0.03 if k == 0 else 0.0, 0)
			mi.scale = Vector3.ONE * (0.62 - 0.07 * i) * BOIL[since] * (1.12 if k == 0 else 1.0)
