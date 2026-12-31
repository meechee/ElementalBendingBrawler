class_name FxShapes
extends RefCounted
## Drawn shapes for move effects, made in code. Each trade has its own
## vocabulary: straight chunky facets for earth, tapering ribbons and round
## drops for water, thin open arcs for air, pointed licks with hollow cores
## for fire.


const CRACK_SHADER: Shader = preload("res://game/vfx/paint/crack.gdshader")
## How many different cracks, holes and rings there are.
const VARIANTS: int = 5

static var _kept: Dictionary[String, ArrayMesh] = {}
static var _inks: Dictionary[Color, ShaderMaterial] = {}


static func kept() -> int:
	return _kept.size()


## A jagged crack on the floor (XZ plane), a metre long: a few forked,
## straight-edged strokes from the centre. Show it with crack_node().
static func crack(any_seed: int, arms: int = 6, width: float = 0.07) -> ArrayMesh:
	var seed_value: int = posmod(any_seed, VARIANTS)
	var key: String = "crack %d %d %.3f" % [seed_value, arms, width]
	if not _kept.has(key):
		BrushStock.note(&"crack", [arms, width])
		var st: SurfaceTool = _crack_tool()
		for a: int in arms:
			var angle: float = TAU * (a + DrawnFx.rnd(seed_value, a) * 0.7) / arms
			var length: float = 0.55 + 0.45 * DrawnFx.rnd(seed_value, a + 20)
			_stroke(st, Vector2.ZERO, angle, length, width * (0.7 + 0.6 * DrawnFx.rnd(seed_value, a + 40)), seed_value + a * 7, 2)
		_kept[key] = st.commit()
	return _kept[key]


## A ring of strokes that run outwards through a circle of `radius` metres.
static func crack_ring(any_seed: int, radius: float, width: float) -> ArrayMesh:
	var seed_value: int = posmod(any_seed, VARIANTS)
	var key: String = "ring %d %.1f %.3f" % [seed_value, radius, width]
	if not _kept.has(key):
		BrushStock.note(&"ring", [radius, width])
		var st: SurfaceTool = _crack_tool()
		var count: int = clampi(int(radius * 5.0), 12, 44)
		for i: int in count:
			var a: float = TAU * (i + DrawnFx.rnd(seed_value, i) * 0.6) / count
			_stroke(st, Vector2(cos(a), sin(a)) * (radius - 0.5), a + (DrawnFx.rnd(seed_value, i + 60) - 0.5) * 1.2,
				0.7 + 0.8 * DrawnFx.rnd(seed_value, i + 20), width, seed_value + i, 1)
		_kept[key] = st.commit()
	return _kept[key]


## A crack to put on the floor. Its instance parameters `grown` and `open`
## run it out and close it.
static func crack_node(mesh: ArrayMesh, colour: Color) -> MeshInstance3D:
	if not _inks.has(colour):
		var ink := ShaderMaterial.new()
		ink.shader = CRACK_SHADER
		ink.set_shader_parameter(&"colour", colour)
		_inks[colour] = ink
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _inks[colour]
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


static func _crack_tool() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_custom_format(0, SurfaceTool.CUSTOM_RGB_FLOAT)
	return st


static func _stroke(st: SurfaceTool, from: Vector2, angle: float, length: float, width: float, seed_value: int, forks: int) -> void:
	var at: Vector2 = from
	var segs: int = 3
	var w: float = width
	for s: int in segs:
		var bend: float = angle + (DrawnFx.rnd(seed_value, s) - 0.5) * 1.1
		var to: Vector2 = at + Vector2(cos(bend), sin(bend)) * length / segs
		var w_next: float = w * (0.62 if s < segs - 1 else 0.0)
		var n: Vector2 = (to - at).orthogonal().normalized()
		for p: Array in [[at, -w], [at, w], [to, w_next], [at, -w], [to, w_next], [to, -w_next]]:
			var middle: Vector2 = p[0]
			var side: Vector2 = n * float(p[1]) * 0.5
			st.set_custom(0, Color(side.x, 0.0, side.y))
			st.set_normal(Vector3.UP)
			st.add_vertex(Vector3(middle.x, 0, middle.y))
		if forks > 0 and s == 1:
			_stroke(st, at, bend + (0.8 if DrawnFx.rnd(seed_value, 9) > 0.5 else -0.8), length * 0.45, w * 0.7, seed_value + 31, forks - 1)
		at = to
		w = w_next


## A hole broken in the floor (XZ plane), a metre in radius: an uneven
## many-cornered patch.
static func pit(any_seed: int, corners: int = 13) -> ArrayMesh:
	var seed_value: int = posmod(any_seed, VARIANTS)
	var key: String = "pit %d %d" % [seed_value, corners]
	if _kept.has(key):
		return _kept[key]
	BrushStock.note(&"pit", [corners])
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rim := PackedVector3Array()
	for i: int in corners:
		var a: float = TAU * (i + 0.6 * DrawnFx.rnd(seed_value, i + 300)) / corners
		var r: float = (0.72 + 0.42 * DrawnFx.rnd(seed_value, i + 330) * (1.0 if i % 2 == 0 else 0.4))
		rim.append(Vector3(cos(a), 0, sin(a)) * r)
	for i: int in corners:
		for p: Vector3 in [Vector3.ZERO, rim[i], rim[(i + 1) % corners]]:
			st.add_vertex(p)
	st.generate_normals()
	_kept[key] = st.commit()
	return _kept[key]


## A dust puff: a lumpy cloud outline made of overlapping round lobes, flat
## in the XY plane (billboard it).
static func puff(seed_value: int, lobes: int = 6, radius: float = 0.5) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for l: int in lobes + 1:
		var c := Vector2.ZERO
		var r: float = radius * 0.62
		if l > 0:
			var a: float = TAU * l / lobes + DrawnFx.rnd(seed_value, l)
			c = Vector2(cos(a), sin(a) * 0.7) * radius * 0.55
			r = radius * (0.32 + 0.22 * DrawnFx.rnd(seed_value, l + 11))
		for i: int in 10:
			var a0: float = TAU * i / 10
			var a1: float = TAU * (i + 1) / 10
			st.add_vertex(Vector3(c.x, c.y, 0))
			st.add_vertex(Vector3(c.x + cos(a0) * r, c.y + sin(a0) * r, 0))
			st.add_vertex(Vector3(c.x + cos(a1) * r, c.y + sin(a1) * r, 0))
	return st.commit()


## A straight tapered speed line along -Z, flat in XZ.
static func streak(length: float, width: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for p: Vector3 in [Vector3(-width * 0.5, 0, 0), Vector3(width * 0.5, 0, 0), Vector3(0, 0, -length)]:
		st.add_vertex(p)
	return st.commit()


## A ribbon through a list of points, widest in the middle, tapering to both
## ends, facing `towards` (usually the camera).
static func strip(points: PackedVector3Array, width: float, towards: Vector3, taper_head: float = 0.5) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n: int = points.size()
	if n < 2:
		return null
	var left := PackedVector3Array()
	var right := PackedVector3Array()
	for i: int in n:
		var dir: Vector3 = (points[mini(i + 1, n - 1)] - points[maxi(i - 1, 0)]).normalized()
		var side: Vector3 = dir.cross((towards - points[i]).normalized())
		if side.length_squared() < 0.0001:
			side = dir.cross(Vector3.UP)
		side = side.normalized()
		var u: float = float(i) / (n - 1)
		var w: float = width * minf(1.0, u / maxf(taper_head, 0.01)) * minf(1.0, (1.0 - u) / 0.6) if u < 1.0 else 0.0
		w = width * pow(sin(PI * pow(u, 0.6)), 0.8) if taper_head > 0.0 else width * (1.0 - u)
		left.append(points[i] - side * w * 0.5)
		right.append(points[i] + side * w * 0.5)
	for i: int in n - 1:
		for p: Vector3 in [left[i], right[i], right[i + 1], left[i], right[i + 1], left[i + 1]]:
			st.add_vertex(p)
	return st.commit()


## A flame lick in the XY plane, base at the origin, tip up. `hollow` cuts a
## smaller lick out of the middle so it reads as a drawn flame.
static func lick(height: float, width: float, lean: float = 0.0, hollow: float = 0.0, segments: int = 8) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var outer_l := PackedVector2Array()
	var outer_r := PackedVector2Array()
	for i: int in segments + 1:
		var u: float = float(i) / segments
		var w: float = width * 0.5 * sin(PI * pow(u, 0.55)) * (1.0 - u * 0.25)
		var x: float = lean * u * u + sin(u * 5.0) * width * 0.12 * u
		outer_l.append(Vector2(x - w, u * height))
		outer_r.append(Vector2(x + w, u * height))
	for i: int in segments:
		var inner: float = hollow if (i > 0 and i < segments - 2) else 0.0
		for side: Array in [[outer_l, 1.0], [outer_r, -1.0]]:
			var edge: PackedVector2Array = side[0]
			var mid0: Vector2 = (outer_l[i] + outer_r[i]) * 0.5
			var mid1: Vector2 = (outer_l[i + 1] + outer_r[i + 1]) * 0.5
			var in0: Vector2 = edge[i].lerp(mid0, 1.0 - inner)
			var in1: Vector2 = edge[i + 1].lerp(mid1, 1.0 - inner)
			for p: Vector2 in [edge[i], edge[i + 1], in1, edge[i], in1, in0]:
				st.add_vertex(Vector3(p.x, p.y, 0))
	return st.commit()


## An open arc in the XZ plane: a thin crescent that does not close. Air.
static func arc(radius: float, start_deg: float, sweep_deg: float, width: float, segments: int = 16) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var prev_in := Vector3.ZERO
	var prev_out := Vector3.ZERO
	for i: int in segments + 1:
		var u: float = float(i) / segments
		var a: float = deg_to_rad(start_deg + sweep_deg * u)
		var w: float = width * sin(PI * pow(u, 0.7))
		var d := Vector3(sin(a), 0, -cos(a))
		var p_in: Vector3 = d * (radius - w * 0.5)
		var p_out: Vector3 = d * (radius + w * 0.5)
		if i > 0:
			for p: Vector3 in [prev_in, prev_out, p_out, prev_in, p_out, p_in]:
				st.add_vertex(p)
		prev_in = p_in
		prev_out = p_out
	return st.commit()


## A teardrop in the XY plane, point up.
static func drop(size: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pts := PackedVector2Array()
	for i: int in 12:
		var a: float = TAU * i / 12
		var r: float = size * 0.5
		var y: float = sin(a) * r
		pts.append(Vector2(cos(a) * r * (1.0 - maxf(y, 0.0) / size), y + maxf(sin(a), 0.0) * size * 0.6))
	for i: int in 12:
		st.add_vertex(Vector3.ZERO)
		st.add_vertex(Vector3(pts[i].x, pts[i].y, 0))
		st.add_vertex(Vector3(pts[(i + 1) % 12].x, pts[(i + 1) % 12].y, 0))
	return st.commit()
