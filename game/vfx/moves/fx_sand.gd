class_name FxSand
extends DrawnFx
## Sand knocked off a pair of hands: a few handfuls of grains, each just
## behind the one before, that fall straight to the floor and are gone in it.
## Nothing stays hanging in front of the fighter.

## Metres a second, each second: a little slower than in life, so that a few
## drawings of it are seen.
const FALLS: float = 6.5
const HANDFULS: int = 2
## Seconds between one handful and the next.
const BEHIND: float = 0.05
const GRAINS: int = 9
## How deep a handful is when it leaves the hands, in metres.
const DEEP: float = 0.20

static var _kept: Dictionary[int, ArrayMesh] = {}

var size: float = 1.0
var seed_value: int = 0
## Metres from the hands down to the floor.
var drop: float = 1.0
var _falling: Array[MeshInstance3D] = []


static func make(big: float, seed_number: int, down: float) -> FxSand:
	var s := FxSand.new()
	s.size = big
	s.seed_value = seed_number
	s.drop = maxf(down, 0.1)
	return s


func _build() -> void:
	drawings = ceili((sqrt(2.0 * (drop + DEEP * size) / FALLS) + BEHIND * HANDFULS) / (Sim.POSE_TICKS * Sim.DT))
	for i: int in HANDFULS:
		var tones: Array[Color] = EarthFx.DUST_TONES
		var grains: MeshInstance3D = Paint.node(handful(posmod(seed_value + i * 2, Paint.VARIANTS)), Paint.stroke(tones, seed_value + i, Paint.CLEAN))
		add_child(grains)
		_falling.append(grains)


static func kept() -> int:
	return _kept.size()


## Short upright strokes as fine as the fighter's own lines: any broader and
## it is rice, not sand.
static func handful(variant: int) -> ArrayMesh:
	if not _kept.has(variant):
		BrushStock.note(&"handful", [])
		var strokes: Array[Dictionary] = []
		for i: int in GRAINS:
			var out: float = 0.055 * sqrt(rnd(variant, i + 1))
			var turn: float = TAU * (i + rnd(variant, i + 20)) / GRAINS
			var at := Vector3(cos(turn) * out, -DEEP * rnd(variant, i + 40), sin(turn) * out)
			var long: float = 0.03 + 0.05 * rnd(variant, i + 60)
			strokes.append({
				"points": PackedVector3Array([at, at - Vector3(0, long * 0.5, 0), at - Vector3(0, long, 0)]),
				"width": 0.006 + 0.005 * rnd(variant, i + 80), "shape": Paint.LEAF,
			})
		_kept[variant] = Paint.many(strokes)
	return _kept[variant]


func _draw_age(age: float) -> void:
	for i: int in _falling.size():
		var since: float = age * Sim.POSE_TICKS * Sim.DT - BEHIND * i
		var grains: MeshInstance3D = _falling[i]
		grains.visible = since >= 0.0
		# The first grains of a handful are the fastest, so it draws out.
		grains.position.y = -0.5 * FALLS * since * since
		grains.scale = Vector3(1.0 + since, 1.0 + 2.4 * since, 1.0 + since) * size
