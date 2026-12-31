class_name Paint
extends RefCounted
## The brush the move effects are painted with. A stroke is a mesh that knows
## only its centre line; the shader turns it to the eye, bites its sides and
## runs it dry. Colours come in threes: the paint, its light and its dark.

const STROKE: Shader = preload("res://game/vfx/paint/stroke.gdshader")
const CLOUD: Shader = preload("res://game/vfx/paint/cloud.gdshader")

## Splashes are built once per kind in a few variants, so a hit in the middle
## of a fight builds nothing.
const VARIANTS: int = 5
## A stroke that comes to a point at both ends, and paint for it: clean sides,
## nothing running dry. Age it with `full`.
const LEAF := Vector3(0.0, 1.0, 0.0)
const CLEAN: Dictionary = {&"dry_from": 0.95, &"ragged": 0.0, &"bristles": 1.0, &"drag": 1.0, &"head": 0.0}

static var _card: QuadMesh
static var _kept: Dictionary[String, ArrayMesh] = {}


static func kept() -> int:
	return _kept.size()


## Paint for strokes. `tones` is [main, light, dark].
static func stroke(tones: Array[Color], seed_value: int, options: Dictionary = {}) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = STROKE
	m.set_shader_parameter(&"main_color", tones[0])
	m.set_shader_parameter(&"light_color", tones[1])
	m.set_shader_parameter(&"dark_color", tones[2])
	m.set_shader_parameter(&"seed", float(posmod(seed_value, 997)) * 0.371)
	for key: StringName in options:
		m.set_shader_parameter(key, options[key])
	return m


static func cloud(tones: Array[Color], seed_value: int, options: Dictionary = {}) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = CLOUD
	m.set_shader_parameter(&"main_color", tones[0])
	m.set_shader_parameter(&"light_color", tones[1])
	m.set_shader_parameter(&"dark_color", tones[2])
	m.set_shader_parameter(&"seed", float(posmod(seed_value, 613)) * 0.731)
	for key: StringName in options:
		m.set_shader_parameter(key, options[key])
	return m


## Whether this mesh is a stroke or a cloud. Its shape is made in the shader, so
## in any other material it is a flat box.
static func is_paint(mesh: MeshInstance3D) -> bool:
	var paint := mesh.material_override as ShaderMaterial
	return paint != null and (paint.shader == STROKE or paint.shader == CLOUD)


static func node(mesh: Mesh, material: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = material
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = 2.0
	return mi


## A billow standing on the floor at its own origin, `wide` by `tall` metres.
static func billow(wide: float, tall: float, material: Material) -> MeshInstance3D:
	if _card == null:
		_card = QuadMesh.new()
		_card.size = Vector2.ONE
		_card.center_offset = Vector3(0, 0.40, 0)
	var mi: MeshInstance3D = node(_card, material)
	mi.scale = Vector3(wide, tall, wide)
	return mi


## A stroke through `points`, head first, `width` metres at its broadest.
## `shape` is the width at the head, the middle and the tail, as shares.
static func through(points: PackedVector3Array, width: float, shape: Vector3 = Vector3(0.35, 1.0, 0.55)) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_lay(st, points, width, shape, 0.5)
	return st.commit()


## Several strokes in one mesh: [{points, width, shape}, ...].
static func many(strokes: Array[Dictionary]) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in strokes.size():
		var s: Dictionary = strokes[i]
		_lay(st, s["points"], s["width"], s.get("shape", Vector3(0.35, 1.0, 0.55)), fposmod(i * 0.618, 1.0))
	return st.commit()


## The strokes that `lay` returns, as one mesh, laid the first time `key` is
## asked for and kept.
static func once(key: String, lay: Callable) -> ArrayMesh:
	if not _kept.has(key):
		_kept[key] = many(lay.call())
	return _kept[key]


## A splash: strokes thrown out from the origin and ending in points, around
## `axis` within `open` degrees of it (180 for all round). `near` is the share
## of the length left bare in the middle; `flat` 1 lays them all in the plane
## the axis stands on; `shape` is as for through(): thick at the root unless
## told otherwise, LEAF for a point at both ends.
static func splash(any_seed: int, count: int, length: float, width: float, axis: Vector3, open: float, near: float = 0.10,
		flat: float = 0.0, shape: Vector3 = Vector3(1.0, 0.58, 0.0)) -> ArrayMesh:
	var seed_value: int = posmod(any_seed, VARIANTS)
	# In steps nobody can see, so that hits of nearly the same size share one.
	length = snappedf(length, 0.1)
	width = maxf(snappedf(width, 0.02), 0.02)
	var key: String = "%d %d %.2f %.3f %s %.0f %.2f %.1f %.1f" % [seed_value, count, length, width, axis, open, near, flat, shape.x]
	if _kept.has(key):
		return _kept[key]
	BrushStock.note(&"splash", [count, length, width, axis, open, near, flat, shape])
	var strokes: Array[Dictionary] = []
	var a: Vector3 = axis.normalized()
	var u: Vector3 = a.cross(Vector3.UP if absf(a.y) < 0.9 else Vector3.RIGHT).normalized()
	var v: Vector3 = a.cross(u)
	for i: int in count:
		var turn: float = TAU * (i + 0.8 * DrawnFx.rnd(seed_value, i + 1)) / count
		var off: float = deg_to_rad(open) * (0.45 + 0.55 * DrawnFx.rnd(seed_value, i + 40))
		var way: Vector3 = (a * cos(off) + (u * cos(turn) + v * sin(turn)) * sin(off)).normalized()
		way = (way - a * way.dot(a) * flat).normalized()
		var reach: float = length * (0.45 + 0.55 * DrawnFx.rnd(seed_value, i + 80))
		var bend: Vector3 = way.cross(a) * reach * (DrawnFx.rnd(seed_value, i + 120) - 0.5) * 0.12
		strokes.append({
			# The middle of the stroke, not of the splash: with the two close
			# together it is broad at once and looks like a bone.
			"points": PackedVector3Array([way * reach * near, way * reach * lerpf(near, 1.0, 0.30) + bend, way * reach]),
			"width": width * (0.6 + 0.8 * DrawnFx.rnd(seed_value, i + 160)), "shape": shape,
		})
	_kept[key] = many(strokes)
	return _kept[key]


## Sand kicked up off the floor: `count` strokes that leap from a ring round
## the middle, `inner` wide, lean outwards and curl over at the top. They
## leave the middle free, so whoever stamped can be seen in it.
static func crown(any_seed: int, count: int, inner: float, reach: float, tall: float, width: float, shape: Vector3 = LEAF) -> ArrayMesh:
	var seed_value: int = posmod(any_seed, VARIANTS)
	inner = snappedf(inner, 0.05)
	reach = snappedf(reach, 0.1)
	tall = snappedf(tall, 0.1)
	width = maxf(snappedf(width, 0.02), 0.02)
	var key: String = "crown %d %d %.2f %.2f %.2f %.3f %s" % [seed_value, count, inner, reach, tall, width, shape]
	if _kept.has(key):
		return _kept[key]
	BrushStock.note(&"crown", [count, inner, reach, tall, width, shape])
	var strokes: Array[Dictionary] = []
	for i: int in count:
		var turn: float = TAU * (i + 0.8 * DrawnFx.rnd(seed_value, i + 1)) / count
		var way := Vector3(cos(turn), 0.0, sin(turn))
		var aside: Vector3 = Vector3(-way.z, 0.0, way.x) * (DrawnFx.rnd(seed_value, i + 120) - 0.5) * 0.30 * reach
		var much: float = 0.40 + 0.60 * DrawnFx.rnd(seed_value, i + 80)
		var steep: float = 0.75 + 0.5 * DrawnFx.rnd(seed_value, i + 40)
		var top: float = tall * much * steep
		strokes.append({
			"points": PackedVector3Array([
				way * inner, way * (inner + reach * much * 0.36) + Vector3(0, top * 0.74, 0), way * (inner + reach * much) + aside + Vector3(0, top * 0.90, 0)]),
			"width": width * (0.6 + 0.8 * DrawnFx.rnd(seed_value, i + 160)), "shape": shape,
		})
	_kept[key] = many(strokes)
	return _kept[key]


## An arc round the up axis, in degrees, 0 being -Z.
static func arc(radius: float, from: float, sweep: float, steps: int = 14, climb: float = 0.0, widen: float = 0.0) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i: int in steps + 1:
		var u: float = float(i) / steps
		var a: float = deg_to_rad(from + sweep * u)
		out.append(Vector3(sin(a), 0, -cos(a)) * (radius + widen * u) + Vector3(0, climb * u, 0))
	return out


static func _lay(st: SurfaceTool, points: PackedVector3Array, width: float, shape: Vector3, own: float) -> void:
	# Three points are enough to describe a stroke; it is drawn through more.
	var line: PackedVector3Array = points if points.size() > 5 else _round_off(points, 9)
	var n: int = line.size()
	var row: Array[Array] = []
	for i: int in n:
		var u: float = float(i) / (n - 1)
		var run: Vector3 = (line[mini(i + 1, n - 1)] - line[maxi(i - 1, 0)]).normalized()
		var w: float = lerpf(shape.x, shape.y, minf(u / 0.35, 1.0)) if u < 0.35 else lerpf(shape.y, shape.z, (u - 0.35) / 0.65)
		row.append([line[i], run, u, w * width * 0.5])
	for i: int in n - 1:
		var a: Array = row[i]
		var b: Array = row[i + 1]
		for corner: Array in [[a, -1.0], [a, 1.0], [b, 1.0], [a, -1.0], [b, 1.0], [b, -1.0]]:
			var r: Array = corner[0]
			st.set_normal(r[1])
			st.set_uv(Vector2(r[2], float(corner[1]) * 0.5 + 0.5))
			st.set_uv2(Vector2(float(r[3]) * float(corner[1]), 0.0))
			st.set_color(Color(own, 0, 0))
			st.add_vertex(r[0])


static func _round_off(points: PackedVector3Array, steps: int) -> PackedVector3Array:
	var n: int = points.size()
	if n < 3:
		var straight := PackedVector3Array()
		for i: int in steps:
			straight.append(points[0].lerp(points[n - 1], float(i) / (steps - 1)))
		return straight
	var out := PackedVector3Array()
	for i: int in steps:
		var at: float = float(i) / (steps - 1) * (n - 1)
		var k: int = mini(int(at), n - 2)
		var before: Vector3 = points[k - 1] if k > 0 else points[0] * 2.0 - points[1]
		var after: Vector3 = points[k + 2] if k + 2 < n else points[n - 1] * 2.0 - points[n - 2]
		out.append(points[k].cubic_interpolate(points[k + 1], before, after, at - k))
	return out
