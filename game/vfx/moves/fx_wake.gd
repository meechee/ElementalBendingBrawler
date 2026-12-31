class_name FxWake
extends DrawnFx
## The dust something drags through the air behind it: short thin lines and a
## few round puffs, laid down where it has been as it goes. A wake is only ever
## as long as the way that was really gone, and when that ends its tail catches
## up. It lies still where it was laid, so the thing seems to go faster than any
## line that is stuck to it.
##
## Who makes one says where it has been (`_way`), how the lines lie round that
## way (`_beside`), and keeps `come` up to date.

## A line begins every so many metres of the way.
const LINES: float = 0.30
## Drawings the tail takes to catch up once it is over.
const DRY: float = 4.0
## How far dust spreads and sinks in that time, metres.
const SPREADS: float = 0.10
const SINKS: float = 0.07

static var _leaf: ArrayMesh

var seed_value: int = 0
## Metres of the way that are drawn, how close behind they begin, and how far
## it can go at the most.
var long: float = 3.6
var behind: float = 0.16
var reach: float = 2.5
## Metres gone so far.
var come: float = 0.0
## The thin lines are this wide, metres, and the few broad ones that much more.
var fine: float = 0.014
var broad: float = 0.026
## A puff lies every so many metres; 0 for none.
var puffs: float = 0.0
var _over: int = -1
var _lines: Array[MeshInstance3D] = []
var _puffs: Array[MeshInstance3D] = []
var _picture: float = -1.0


## Where the middle of it was after `s` metres, in this node's own space.
func _way(s: float) -> Vector3:
	return Vector3(0, 0, -s)


## Where line `i` lies beside that, for one that has been there for `old` of
## its time, 0 to 1.
func _beside(_i: int, _old: float) -> Vector3:
	return Vector3.ZERO


## It is over, this far from where it began.
func stop(at: float) -> void:
	if _over < 0:
		come = at
		_over = Stepped.tick()


func _build() -> void:
	# It says itself when it is done.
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
	for i: int in (floori(reach / puffs) if puffs > 0.0 else 0):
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


func _lay_out(dried: float) -> void:
	var nose: float = come - behind
	var tail: float = lerpf(maxf(come - long, 0.0), come, dried)
	for i: int in _lines.size():
		var from: float = (i + 0.8 * rnd(seed_value, i)) * LINES
		var a: float = maxf(from, tail)
		var b: float = minf(from + 0.45 + 0.75 * rnd(seed_value, i + 100), nose)
		var line: MeshInstance3D = _lines[i]
		line.visible = b - a > 0.06
		if not line.visible:
			continue
		var old: float = clampf((come - (a + b) * 0.5) / long + dried, 0.0, 1.0)
		var off: Vector3 = _beside(i, old) - Vector3(0, SINKS * old, 0)
		var head: Vector3 = _way(b) + off
		var end: Vector3 = _way(a) + off * 1.08
		var way: Vector3 = head - end
		line.visible = way.length() > 0.05 and absf(way.normalized().y) < 0.99
		if not line.visible:
			continue
		var wide: float = (fine + broad * pow(rnd(seed_value, i + 300), 2.0)) * (1.0 - 0.75 * old)
		line.transform = Transform3D(Basis.looking_at(way) * Basis.from_scale(Vector3(1.0, wide, way.length())), end)
	for i: int in _puffs.size():
		# The first is out of the reach of whoever threw it.
		var s: float = (i + 1.40 + 0.35 * rnd(seed_value, i + 400)) * puffs
		var puff: MeshInstance3D = _puffs[i]
		var old: float = clampf((come - s) / long + dried, 0.0, 1.0)
		puff.visible = s < nose and old < 1.0
		if not puff.visible:
			continue
		var size: float = (0.13 + 0.09 * rnd(seed_value, i + 500)) * (0.55 + 0.75 * sqrt(old))
		puff.position = _way(s) + _beside(i + 40, old) * 0.6 - Vector3(0, size * 0.4 + SINKS * old, 0)
		puff.scale = Vector3(size * 1.15, size, size)
		(puff.material_override as ShaderMaterial).set_shader_parameter(&"wear", old * old)
