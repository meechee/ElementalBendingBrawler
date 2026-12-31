class_name FxCobbleTrail
extends DrawnFx
## The dust a thrown cobble drags through the air: short thin lines and a few
## round puffs, laid down where the stone has been as it goes. It is only ever
## as long as the way the stone has really come, and when the stone breaks on
## somebody it stops there and its tail catches up. The throw is over in a
## fifth of a second, which is quicker than an eye can find it from behind the
## thrower; this shows where it went for a few drawings more.

## How far to the side of the true line a cobble starts, and how high its
## flight arcs above that line. See earth_cobble.gd.
const SIDE: float = 0.46
const LOB: float = 0.26
## How far ahead of the true shot the drawn one starts. The shot is born at
## the body and the fist is an arm's length out; the drawing waits for it.
const LEAD: float = 0.62
## Radius of a cobble, for the pieces it breaks into.
const COBBLE: float = 0.19
## Metres of the way behind the stone that are drawn, and how close to the
## stone they come.
const LONG: float = 3.6
const BEHIND: float = 0.16
## A line begins every so many metres of the way, and a puff.
const LINES: float = 0.30
const PUFFS: float = 0.95
## Drawings the tail takes to catch up once the stone is gone.
const DRY: float = 4.0
## How far dust spreads and sinks in that time, metres.
const SPREADS: float = 0.10
const SINKS: float = 0.07

static var _leaf: ArrayMesh

var seed_value: int = 0
var side: float = -1.0
var reach: float = 2.5
## Metres the stone has come. Whoever throws it keeps this up to date.
var come: float = 0.0
var _over: int = -1
var _lines: Array[MeshInstance3D] = []
var _puffs: Array[MeshInstance3D] = []
var _picture: int = -1


## Dust for a cobble that leaves on this side of the thrower and may fly
## `how_far`. It goes where the throw begins, -Z the way it flies.
static func make(seed_number: int, which_side: float, how_far: float) -> FxCobbleTrail:
	var t := FxCobbleTrail.new()
	t.seed_value = seed_number
	t.side = which_side
	t.reach = how_far
	return t


## Where a drawn cobble sits relative to the true shot, `u` of the way along
## its reach. +X is the thrower's right, the shot flies towards -Z.
static func offset(u: float, from_side: float) -> Vector3:
	var s: float = clampf(u, 0.0, 1.0)
	return Vector3(from_side * SIDE * (1.0 - s * s), LOB * sin(PI * s), -LEAD * (1.0 - s))


## The stone is gone, this far from where it began.
func stop(at: float) -> void:
	if _over < 0:
		come = at
		_over = Stepped.tick()


func _build() -> void:
	drawings = 1000
	if _leaf == null:
		# One line, a metre long and a metre wide; every piece is this, scaled.
		_leaf = Paint.through(PackedVector3Array([Vector3.ZERO, Vector3(0, 0, -0.5), Vector3(0, 0, -1)]), 1.0, Paint.LEAF)
	var paint: ShaderMaterial = Paint.stroke(EarthFx.DUST_TONES, seed_value, Paint.CLEAN)
	for i: int in ceili(reach / LINES):
		var line: MeshInstance3D = Paint.node(_leaf, paint)
		line.visible = false
		add_child(line)
		_lines.append(line)
	for i: int in floori(reach / PUFFS):
		var puff: MeshInstance3D = Paint.billow(1.0, 1.0, Paint.cloud(EarthFx.DUST_TONES, seed_value + i * 13, {&"loose": 1.0}))
		puff.visible = false
		add_child(puff)
		_puffs.append(puff)


func _process(_delta: float) -> void:
	var dried: float = 0.0
	if _over >= 0:
		dried = Stepped.age(_over) / DRY
		if dried >= 1.0 or dried < 0.0:
			queue_free()
			return
	if Stepped.picture() != _picture:
		_picture = Stepped.picture()
		_lay_out(dried)


## Where the middle of the stone was after `s` metres.
func _way(s: float) -> Vector3:
	return offset(s / reach, side) + Vector3(0, 0, -s)


func _lay_out(dried: float) -> void:
	var nose: float = come - BEHIND
	var tail: float = lerpf(maxf(come - LONG, 0.0), come, dried)
	for i: int in _lines.size():
		var from: float = (i + 0.8 * rnd(seed_value, i)) * LINES
		var a: float = maxf(from, tail)
		var b: float = minf(from + 0.45 + 0.75 * rnd(seed_value, i + 100), nose)
		var line: MeshInstance3D = _lines[i]
		line.visible = b - a > 0.06
		if not line.visible:
			continue
		var turn: float = i * 2.4 + rnd(seed_value, 7) * TAU
		var old: float = clampf((come - (a + b) * 0.5) / LONG + dried, 0.0, 1.0)
		var out: float = COBBLE * (0.30 + 0.65 * rnd(seed_value, i + 200)) + SPREADS * old
		var off := Vector3(cos(turn) * out, sin(turn) * out - SINKS * old, 0.0)
		var head: Vector3 = _way(b) + off
		var end: Vector3 = _way(a) + off * 1.15
		var wide: float = (0.014 + 0.026 * pow(rnd(seed_value, i + 300), 2.0)) * (1.0 - 0.75 * old)
		line.transform = Transform3D(Basis.looking_at(head - end) * Basis.from_scale(Vector3(1.0, wide, head.distance_to(end))), end)
	for i: int in _puffs.size():
		var s: float = (i + 0.55 + 0.35 * rnd(seed_value, i + 400)) * PUFFS
		var puff: MeshInstance3D = _puffs[i]
		var old: float = clampf((come - s) / LONG + dried, 0.0, 1.0)
		puff.visible = s < nose and old < 1.0
		if not puff.visible:
			continue
		var size: float = (0.13 + 0.09 * rnd(seed_value, i + 500)) * (0.55 + 0.75 * sqrt(old))
		puff.position = _way(s) + Vector3((rnd(seed_value, i + 600) - 0.5) * 0.16, (rnd(seed_value, i + 700) - 0.5) * 0.16 - size * 0.4 - SINKS * old, 0.0)
		puff.scale = Vector3(size * 1.15, size, size)
		(puff.material_override as ShaderMaterial).set_shader_parameter(&"wear", old * old)
