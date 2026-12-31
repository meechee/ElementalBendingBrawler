class_name Facets
extends RefCounted
## Cut stone, made in code: a solid whittled by flat cuts, the way stone
## leaves a quarry. It keeps every face as one whole polygon, so a face can
## be painted as one: a worn, lighter border, a drawn line where two faces
## meet, and one flat tone in between.
##
## Cutting one takes milliseconds, which in a fight is a stutter. So stones
## are cut once per kind and variant, one metre big, and the size wanted is
## the scale they are shown at. stock() cuts them all before a match. Each is
## [stone, line, scale]: the painted mesh, the hull its ink outline is drawn
## from, and that scale.

const VARIANTS: int = 6
## Cuts in a small stone; more than this is a boulder.
const PEBBLE: int = 13
## How thick a paving stone a metre wide is cut.
const FLAG: float = 0.35
## The proportions blocks are cut in: height and depth against the width.
const BLOCKS: Array[Vector2] = [
	Vector2(1.0, 1.0), Vector2(1.0, 0.7), Vector2(1.0, 0.5), Vector2(0.7, 1.0), Vector2(0.7, 0.7), Vector2(0.7, 0.5),
	Vector2(0.5, 1.0), Vector2(0.5, 0.7), Vector2(0.35, 0.35), Vector2(0.27, 1.0),
]

static var _kept: Dictionary[String, Array] = {}

## Loops of points, and the way each face looks.
var faces: Array[PackedVector3Array] = []
var normals: Array[Vector3] = []


## A boulder: a ball cut flat on every side, in faces big enough to see.
static func boulder(radius: float, seed_value: int, squash: Vector3 = Vector3.ONE, cuts: int = 26) -> Array:
	var variant: int = posmod(seed_value, VARIANTS)
	var key: String = "b%d,%d" % [variant, cuts]
	if not _kept.has(key):
		var f: Facets = box(Vector3.ONE * 2.6)
		for i: int in cuts:
			var y: float = 1.0 - (i + 0.5) * 2.0 / cuts
			var a: float = i * 2.39996 + variant
			var way := Vector3(cos(a) * sqrt(1.0 - y * y), y, sin(a) * sqrt(1.0 - y * y))
			way += Vector3(_rnd(variant, i * 3) - 0.5, _rnd(variant, i * 3 + 1) - 0.5, _rnd(variant, i * 3 + 2) - 0.5) * 0.75
			f.cut(way.normalized(), (0.80 + 0.17 * _rnd(variant, i + 90)))
		if cuts > PEBBLE:
			f.chip(0.055, 0.45, variant)
		_kept[key] = f.build(0.075, 0.013, variant)
	return [_kept[key][0], _kept[key][1], squash * radius]


## A quarried block, a little out of true, with corners split off and one
## long edge gone.
static func block(wanted: Vector3, seed_value: int) -> Array:
	var variant: int = posmod(seed_value, VARIANTS)
	# The nearest proportions there are, stretched the rest of the way.
	var pick_shape: int = 0
	var nearest: float = INF
	for i: int in BLOCKS.size():
		var off: float = absf(log(wanted.y / wanted.x / BLOCKS[i].x)) + absf(log(wanted.z / wanted.x / BLOCKS[i].y))
		if off < nearest:
			nearest = off
			pick_shape = i
	var size := Vector3(1.0, BLOCKS[pick_shape].x, BLOCKS[pick_shape].y)
	var key: String = "k%d,%d" % [pick_shape, variant]
	if not _kept.has(key):
		var least: float = minf(size.x, minf(size.y, size.z))
		var f: Facets = box(size)
		var half: Vector3 = size * 0.5
		# Each side shaved by a slightly turned plane, so no two are parallel.
		for i: int in 6:
			var way := Vector3.ZERO
			way[i % 3] = 1.0 if i < 3 else -1.0
			var lean := Vector3(_rnd(variant, i * 3 + 5) - 0.5, _rnd(variant, i * 3 + 6) - 0.5, _rnd(variant, i * 3 + 7) - 0.5) * 0.14
			f.cut((way + lean).normalized(), half[i % 3] * (0.95 + 0.05 * _rnd(variant, i + 60)))
		for c: int in 5:
			var pick: int = int(_rnd(variant, 40 + c) * 8.0) % 8
			if _rnd(variant, 50 + c) < 0.7:
				pick |= 2
			var corner := Vector3(1.0 if pick & 1 else -1.0, 1.0 if pick & 2 else -1.0, 1.0 if pick & 4 else -1.0)
			var way := (corner * Vector3(0.5 + _rnd(variant, 60 + c), 0.5 + _rnd(variant, 70 + c), 0.5 + _rnd(variant, 80 + c))).normalized()
			f.cut(way, way.dot(corner * half) - least * (0.12 + 0.26 * _rnd(variant, 90 + c)))
		var side: float = 1.0 if _rnd(variant, 100) < 0.5 else -1.0
		var along_x: bool = size.x >= size.z
		var edge: Vector3 = (Vector3(0.0, 1.0, side * 0.8) if along_x else Vector3(side * 0.8, 1.0, 0.0)).normalized()
		f.cut(edge, edge.dot(Vector3(0.0, half.y, side * half.z) if along_x else Vector3(side * half.x, half.y, 0.0)) - least * (0.10 + 0.08 * _rnd(variant, 101)))
		f.chip(least * 0.06, 0.5, variant)
		_kept[key] = f.build(least * 0.085, least * 0.022, variant)
	return [_kept[key][0], _kept[key][1], wanted / size]


## A broken piece of paving: a flat many-sided slab, thinner at one edge.
static func flag(wide: float, thick: float, seed_value: int) -> Array:
	var variant: int = posmod(seed_value, VARIANTS)
	var key: String = "f%d" % variant
	if not _kept.has(key):
		var f: Facets = box(Vector3(1.5, FLAG, 1.2))
		var sides: int = 5 + variant % 3
		for i: int in sides:
			var a: float = TAU * (i + 0.7 * _rnd(variant, i)) / sides
			var way := Vector3(cos(a), (_rnd(variant, i + 10) - 0.5) * 0.5, sin(a) ).normalized()
			f.cut(way, (0.36 + 0.20 * _rnd(variant, i + 20)))
		f.cut(Vector3((_rnd(variant, 31) - 0.5) * 0.3, 1.0, (_rnd(variant, 32) - 0.5) * 0.3).normalized(), FLAG * 0.40)
		_kept[key] = f.build(FLAG * 0.12, FLAG * 0.042, variant)
	return [_kept[key][0], _kept[key][1], Vector3(wide, thick / FLAG, wide)]


## A flake or splinter knocked off something bigger.
static func shard(size: float, seed_value: int) -> Array:
	var variant: int = posmod(seed_value, VARIANTS)
	var key: String = "s%d" % variant
	if not _kept.has(key):
		var f: Facets = box(Vector3(1.6, 1.0, 0.8))
		for i: int in 9:
			var way := Vector3(_rnd(variant, i * 3) - 0.5, _rnd(variant, i * 3 + 1) - 0.5, _rnd(variant, i * 3 + 2) - 0.5).normalized()
			f.cut(way, (0.30 + 0.26 * absf(way.x) + 0.12 * _rnd(variant, i + 50)))
		_kept[key] = f.build(0.06, 0.045, variant)
	return [_kept[key][0], _kept[key][1], Vector3.ONE * size]


## Cut every stone the moves use, all variants of it. A quarter of a second
## the first time, and nothing after that.
static func stock() -> void:
	for v: int in VARIANTS:
		shard(1.0, v)
		flag(1.0, FLAG, v)
		boulder(1.0, v, Vector3.ONE, PEBBLE)
		boulder(1.0, v, Vector3.ONE, 30)
		for shape: Vector2 in BLOCKS:
			block(Vector3(1.0, shape.x, shape.y), v)


## How many stones have been cut so far. For the check that a fight cuts none.
static func cut_so_far() -> int:
	return _kept.size()


static func box(size: Vector3) -> Facets:
	var f := Facets.new()
	var h: Vector3 = size * 0.5
	for i: int in 3:
		for s: float in [1.0, -1.0]:
			var n := Vector3.ZERO
			n[i] = s
			var u := Vector3.ZERO
			u[(i + 1) % 3] = 1.0
			var v: Vector3 = n.cross(u)
			var loop := PackedVector3Array()
			for c: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				loop.append((n + u * c.x + v * c.y) * h)
			f.faces.append(loop)
			f.normals.append(n)
	return f


## Take off everything in front of the plane n.p = d.
func cut(n: Vector3, d: float) -> void:
	var rim: Array[Vector3] = []
	var next: Array[PackedVector3Array] = []
	var next_n: Array[Vector3] = []
	for i: int in faces.size():
		var loop: PackedVector3Array = faces[i]
		var out := PackedVector3Array()
		for k: int in loop.size():
			var p: Vector3 = loop[k]
			var q: Vector3 = loop[(k + 1) % loop.size()]
			var dp: float = n.dot(p) - d
			var dq: float = n.dot(q) - d
			if dp <= 0.0:
				out.append(p)
			if (dp < 0.0 and dq > 0.0) or (dp > 0.0 and dq < 0.0):
				var hit: Vector3 = p.lerp(q, dp / (dp - dq))
				out.append(hit)
				rim.append(hit)
		out = _tidy(out)
		if out.size() >= 3:
			next.append(out)
			next_n.append(normals[i])
	if rim.size() >= 3:
		var centre := Vector3.ZERO
		for p: Vector3 in rim:
			centre += p
		centre /= rim.size()
		var u: Vector3 = n.cross(Vector3.UP if absf(n.y) < 0.9 else Vector3.RIGHT).normalized()
		var v: Vector3 = n.cross(u)
		rim.sort_custom(func(a: Vector3, b: Vector3) -> bool:
			return atan2((a - centre).dot(v), (a - centre).dot(u)) < atan2((b - centre).dot(v), (b - centre).dot(u)))
		var cap: PackedVector3Array = _tidy(PackedVector3Array(rim))
		if cap.size() >= 3:
			next.append(cap)
			next_n.append(n)
	if next.size() >= 4:
		faces = next
		normals = next_n


## Knock some of the corners off, `deep` metres and a bit: stone that has been
## handled has no sharp points left.
func chip(deep: float, share: float, seed_value: int) -> void:
	var corners: Dictionary[Vector3i, Vector3] = {}
	var looks: Dictionary[Vector3i, Vector3] = {}
	for i: int in faces.size():
		for p: Vector3 in faces[i]:
			corners[_snap(p)] = p
			looks[_snap(p)] = looks.get(_snap(p), Vector3.ZERO) + normals[i]
	var nth: int = 0
	for at: Vector3i in corners:
		nth += 1
		if _rnd(seed_value, nth + 800) > share:
			continue
		var way: Vector3 = (looks[at] + Vector3(_rnd(seed_value, nth + 820), _rnd(seed_value, nth + 840), _rnd(seed_value, nth + 860)) - Vector3.ONE * 0.5).normalized()
		cut(way, way.dot(corners[at]) - deep * (0.5 + 1.1 * _rnd(seed_value, nth + 880)))


static func _tidy(loop: PackedVector3Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	for p: Vector3 in loop:
		if out.is_empty() or out[-1].distance_squared_to(p) > 1e-8:
			out.append(p)
	while out.size() > 1 and out[0].distance_squared_to(out[-1]) <= 1e-8:
		out.remove_at(out.size() - 1)
	return out


## The painted mesh and the outline's hull. `border` is how wide the worn
## edge of a face is, `pen` how wide a line between two faces.
##
## In the painted mesh, COLOR is (worn edge, the face's own tone, how far a
## band of colour is thrown out of line on it, drawn line) and TANGENT points
## from the middle of a face towards the edge.
func build(border: float, pen: float, seed_value: int) -> Array:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var edges: Dictionary[String, Array] = {}
	var corner_normal: Dictionary[Vector3i, Vector3] = {}
	for i: int in faces.size():
		var loop: PackedVector3Array = faces[i]
		var n: Vector3 = normals[i]
		var count: int = loop.size()
		var tone: float = _rnd(seed_value, i + 200)
		var kink: float = _rnd(seed_value, i + 260)
		var centre := Vector3.ZERO
		for p: Vector3 in loop:
			centre += p
		centre /= count
		var ways: Array[Vector3] = []
		var room: float = INF
		for k: int in count:
			var along: Vector3 = (loop[(k + 1) % count] - loop[k]).normalized()
			var out_way: Vector3 = along.cross(n)
			if out_way.dot(loop[k] - centre) < 0.0:
				out_way = -out_way
			ways.append(out_way)
			room = minf(room, out_way.dot(loop[k] - centre))
		var b: float = minf(border, room * 0.42)
		var inner := PackedVector3Array()
		for k: int in count:
			var m1: Vector3 = -ways[(k - 1 + count) % count]
			var m2: Vector3 = -ways[k]
			inner.append(loop[k] + (m1 + m2) * b / maxf(1.0 + m1.dot(m2), 0.35))
		for k: int in range(1, count - 1):
			_tri(st, n, Color(0, tone, kink, 0), Vector3.ZERO, inner[0], inner[k], inner[k + 1])
		for k: int in count:
			var j: int = (k + 1) % count
			_tri(st, n, Color(1, tone, kink, 0), ways[k], loop[k], loop[j], inner[j])
			_tri(st, n, Color(1, tone, kink, 0), ways[k], loop[k], inner[j], inner[k])
			var a: Vector3i = _snap(loop[k])
			var c: Vector3i = _snap(loop[j])
			corner_normal[a] = corner_normal.get(a, Vector3.ZERO) + n
			var key: String = str(a) + str(c) if a < c else str(c) + str(a)
			if not edges.has(key):
				edges[key] = [loop[k], loop[j], n]
			else:
				edges[key].append(n)
	# Pen lines where two faces meet. Not on every edge, never the same weight
	# from end to end, and some run out before they reach the far corner.
	var which: int = 0
	for key: String in edges:
		var e: Array = edges[key]
		which += 1
		if e.size() < 4 or (e[2] as Vector3).dot(e[3]) > 0.955 or _rnd(seed_value, which + 400) < 0.12:
			continue
		var p: Vector3 = e[0]
		var q: Vector3 = e[1]
		var up: Vector3 = ((e[2] as Vector3) + (e[3] as Vector3)).normalized()
		var w0: float = pen * (0.6 + 1.1 * _rnd(seed_value, which + 500))
		var w1: float = pen * (0.6 + 1.1 * _rnd(seed_value, which + 600))
		if p.distance_to(q) > pen * 14.0 and _rnd(seed_value, which + 650) < 0.42:
			w1 = 0.0
			q = p.lerp(q, 0.45 + 0.45 * _rnd(seed_value, which + 660))
		_pen_line(st, up, pen, PackedVector3Array([p, p.lerp(q, 0.35 + 0.3 * _rnd(seed_value, which + 700)), q]), PackedFloat32Array([w0, maxf(w0, w1), w1]))
	# A few hairline cracks that start at an edge and run into the face.
	for i: int in faces.size():
		var loop: PackedVector3Array = faces[i]
		var middle := Vector3.ZERO
		for p: Vector3 in loop:
			middle += p
		middle /= loop.size()
		for c: int in 2:
			var pick: int = i * 5 + c
			var k: int = int(_rnd(seed_value, pick + 900) * loop.size()) % loop.size()
			var from: Vector3 = loop[k].lerp(loop[(k + 1) % loop.size()], 0.2 + 0.6 * _rnd(seed_value, pick + 930))
			var into: Vector3 = middle - from
			if into.length() < pen * 13.0 or _rnd(seed_value, pick + 960) < 0.45:
				continue
			var across: Vector3 = into.cross(normals[i]).normalized() * into.length()
			var turn: float = _rnd(seed_value, pick + 990) - 0.5
			var knee: Vector3 = from + into * 0.30 + across * turn * 0.35
			_pen_line(st, normals[i], pen, PackedVector3Array([from, knee, from + into * (0.55 + 0.45 * _rnd(seed_value, pick + 1020)) - across * turn * 0.25]),
				PackedFloat32Array([pen * 1.1, pen * 0.7, 0.0]))
	var hull := SurfaceTool.new()
	hull.begin(Mesh.PRIMITIVE_TRIANGLES)
	hull.set_custom_format(0, SurfaceTool.CUSTOM_RGB_FLOAT)
	for i: int in faces.size():
		var loop: PackedVector3Array = faces[i]
		for k: int in range(1, loop.size() - 1):
			for p: Vector3 in _wound(loop[0], loop[k], loop[k + 1], normals[i]):
				hull.set_normal((corner_normal.get(_snap(p), normals[i]) as Vector3).normalized())
				hull.set_color(Color(1, 0, 0))
				hull.set_custom(0, Color(p.x, p.y, p.z))
				hull.add_vertex(p)
	return [st.commit(), hull.commit()]


## An ink stroke laid on the stone, `wide` metres at each of its points.
static func _pen_line(st: SurfaceTool, up: Vector3, pen: float, at: PackedVector3Array, wide: PackedFloat32Array) -> void:
	var ink := Color(0, 0.5, 0.5, 1)
	var lift: Vector3 = up * pen * 0.35
	for i: int in at.size() - 1:
		var side: Vector3 = (at[i + 1] - at[i]).normalized().cross(up) * 0.5
		var a: Vector3 = at[i] + lift
		var b: Vector3 = at[i + 1] + lift
		_tri(st, up, ink, Vector3.ZERO, a - side * wide[i], a + side * wide[i], b + side * wide[i + 1])
		if wide[i + 1] > 0.0:
			_tri(st, up, ink, Vector3.ZERO, a - side * wide[i], b + side * wide[i + 1], b - side * wide[i + 1])


static func _tri(st: SurfaceTool, n: Vector3, colour: Color, way: Vector3, a: Vector3, b: Vector3, c: Vector3) -> void:
	for p: Vector3 in _wound(a, b, c, n):
		st.set_normal(n)
		st.set_tangent(Plane(way, 1.0))
		st.set_color(colour)
		st.add_vertex(p)


## Godot's front faces are wound clockwise.
static func _wound(a: Vector3, b: Vector3, c: Vector3, n: Vector3) -> PackedVector3Array:
	if (b - a).cross(c - a).dot(n) < 0.0:
		return PackedVector3Array([a, b, c])
	return PackedVector3Array([a, c, b])


static func _snap(p: Vector3) -> Vector3i:
	return Vector3i((p * 2000.0).round())


static func _rnd(a: int, b: int) -> float:
	return float(hash([a, b, 517]) % 10000) / 10000.0
