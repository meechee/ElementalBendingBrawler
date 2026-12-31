shader_type spatial;
render_mode unshaded, cull_disabled, skip_vertex_transform, shadows_disabled, alpha_to_coverage;
// One drawn stroke in three flat tones, with clean sides. Towards its tail
// it splits into a few long points, and as it wears the splits run up it
// until it has come apart. Nothing in it is see-through: a point is painted
// or it is not.
//
// The mesh is a centre line. NORMAL is the way the stroke runs, UV2.x how
// far to push the point sideways, UV is (along 0..1, across 0..1), COLOR.r a
// number of its own for every stroke in the mesh. With `lie_flat` it lies in
// the mesh's own XZ plane, on the floor; otherwise it turns to the eye.

uniform vec3 main_color : source_color = vec3(0.8);
uniform vec3 light_color : source_color = vec3(1.0);
uniform vec3 dark_color : source_color = vec3(0.5);
uniform float lie_flat = 0.0;
// How far the sides are bitten into, 0..1.
uniform float ragged = 0.45;
// Where along the stroke it starts to split, 0..1.
uniform float dry_from = 0.35;
// Splits across the stroke, and how often one closes again along it.
uniform float bristles = 9.0;
uniform float drag = 2.2;
// 0 fresh, 1 gone. Raised as the effect ages.
uniform float wear = 0.0;
uniform float seed = 0.0;
// How far the head of the stroke is bitten as well.
uniform float head = 0.05;
// Metres the paint is brought towards the eye. It stays where it is on the
// picture and only passes in front of what it would have sunk into.
uniform float forward = 0.0;
// How much of its width is left. A clean stroke ages by getting thin.
uniform float full = 1.0;
// A stroke in the air gets thinner from this many metres before the eye on,
// faster than it comes nearer. A line that is a hair on a fighter four metres
// away would be a beam across the picture where it goes by the camera.
uniform float whole_from = 3.6;

varying float own;

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	vec3 at = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 run = normalize(mat3(MODELVIEW_MATRIX) * NORMAL);
	vec3 across = cross(run, normalize(at));
	float turned = length(across);
	across = across / max(turned, 0.25);
	vec3 up = mat3(MODELVIEW_MATRIX) * vec3(0.0, 1.0, 0.0);
	vec3 flat_across = normalize(cross(run, up) + vec3(0.00001));
	float big = length((MODEL_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	float clear = mix(pow(min(length(at) / whole_from, 1.0), 2.4), 1.0, lie_flat);
	VERTEX = at + mix(across, flat_across, lie_flat) * UV2.x * big * full * clear;
	VERTEX *= max(1.0 - forward / max(length(at), 0.1), 0.25);
	NORMAL = vec3(0.0, 0.0, 1.0);
	own = COLOR.r * 37.0 + seed;
}

void fragment() {
	float u = UV.x;
	float v = UV.y;
	// Few and long: a hair every so often along the whole of the stroke.
	float hair = noise(vec2(u * drag * 0.42 + own * 3.1, v * max(bristles * 0.62, 1.6) + own));
	float side = 1.0 - abs(v * 2.0 - 1.0);
	float gone = smoothstep(dry_from, 1.0, u) * 0.62 + smoothstep(head, 0.0, u) * step(0.001, head) * 0.4 + wear * 1.02;
	gone += ragged * 0.55 * (1.0 - smoothstep(0.0, 0.45, side));
	float left = hair * 0.92 + 0.10 - gone * 0.94;
	float tone = hair * 0.45 + (1.0 - v) * 0.72;
	float soft = max(fwidth(tone), 0.002);
	vec3 col = mix(main_color, light_color, clamp(0.5 + (tone - 0.68) / soft, 0.0, 1.0));
	col = mix(col, dark_color, clamp(0.5 - (tone - 0.36) / soft, 0.0, 1.0));
	ALBEDO = col;
	// The edge is at a half. With MSAA it is smooth, without it is hard.
	ALPHA = clamp(0.5 + left, 0.0, 1.0);
	ALPHA_SCISSOR_THRESHOLD = 0.35;
	ALPHA_ANTIALIASING_EDGE = 0.15;
	ALPHA_TEXTURE_COORDINATE = vec2(0.0);
}
