shader_type spatial;
render_mode unshaded, cull_disabled, skip_vertex_transform, shadows_disabled;
// One stroke of a loaded brush, in three flat tones. The bristles run along
// it; the sides are ragged, and towards its tail the paint runs out and the
// stroke breaks into streaks and crumbs. Nothing in it is see-through: a
// point is painted or it is not.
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
// Where along the stroke the brush starts to run dry, 0..1.
uniform float dry_from = 0.35;
// Bristles across the stroke, and how long a mark each one leaves.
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
	VERTEX = at + mix(across, flat_across, lie_flat) * UV2.x * big;
	VERTEX *= max(1.0 - forward / max(length(at), 0.1), 0.25);
	NORMAL = vec3(0.0, 0.0, 1.0);
	own = COLOR.r * 37.0 + seed;
}

void fragment() {
	float u = UV.x;
	float v = UV.y;
	float hair = noise(vec2(u * drag + own * 3.1, v * bristles + own));
	float fine = noise(vec2(u * drag * 3.3 + own, v * bristles * 2.6 - own * 1.7));
	float b = hair * 0.62 + fine * 0.38;
	float side = 1.0 - abs(v * 2.0 - 1.0);
	float gone = smoothstep(dry_from, 1.0, u) * 0.80 + smoothstep(head, 0.0, u) * 0.6 + wear * 0.95;
	gone += ragged * (1.0 - smoothstep(0.0, 0.55, side));
	if (b < gone * 0.86 - 0.02) {
		discard;
	}
	float tone = b * 0.7 + (1.0 - v) * 0.42 - gone * 0.10;
	vec3 col = mix(main_color, light_color, step(0.66, tone));
	col = mix(col, dark_color, 1.0 - step(0.34, tone));
	ALBEDO = col;
}
