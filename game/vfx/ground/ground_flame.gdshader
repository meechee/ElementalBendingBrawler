shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
// Flames standing on the floor, one to a card: a few tongues joined at the
// foot, each drawn out to a tip that hooks over, ember red at the very edge,
// orange, yellow and a nearly white heart. The same drawing as the flame that
// is thrown (fire.gdshader), standing up.

uniform vec3 main_color : source_color = vec3(0.94, 0.48, 0.16);
uniform vec3 core_color : source_color = vec3(1.0, 0.83, 0.28);
uniform vec3 dark_color : source_color = vec3(0.60, 0.18, 0.08);
uniform vec3 hot_color : source_color = vec3(1.0, 0.96, 0.76);

varying float own;

void vertex() {
	vec2 at = MODEL_MATRIX[3].xz;
	own = fract(sin(dot(at, vec2(12.9898, 78.233))) * 43.17) * 20.0;
}

// How far inside one tongue a spot is.
float tongue(vec2 p, float at, float tall, float fat, float t, float id) {
	float y = p.y / tall;
	float bend = sin(t * 5.4 + id * 2.1 - y * 3.6) * 0.30 + sin(t * 9.1 + id * 4.0 - y * 5.2) * 0.10;
	float x = p.x - at * (1.0 - 0.35 * y) - bend * y * y;
	float w = fat * pow(max(1.0 - y, 0.0), 0.95) * (0.60 + 2.3 * max(y, 0.0) * max(1.0 - y, 0.0));
	return w - abs(x) - max(y - 1.0, 0.0);
}

float body(vec2 p, float t, float fat) {
	float f = tongue(p, 0.0, 0.92 + 0.07 * sin(t * 6.1 + own), 0.40 * fat, t, 1.0 + own);
	f = max(f, tongue(p, -0.40, 0.56 + 0.12 * sin(t * 7.3 + own), 0.25 * fat, t, 2.0 + own));
	return max(f, tongue(p, 0.42, 0.66 + 0.12 * sin(t * 5.7 + own * 2.0), 0.25 * fat, t, 3.0 + own));
}

void fragment() {
	// Twenty pictures a second, like every other drawn effect.
	float t = floor(TIME * 20.0) / 20.0 + own;
	vec2 p = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y);
	float outer = body(p, t, 1.0);
	if (outer < 0.0) {
		discard;
	}
	vec3 col = mix(dark_color, main_color, smoothstep(0.03, 0.05, outer));
	col = mix(col, core_color, smoothstep(0.0, 0.03, body(vec2(p.x * 1.15, p.y * 1.32), t + 0.06, 0.70)));
	col = mix(col, hot_color, smoothstep(0.0, 0.03, body(vec2(p.x * 1.4, p.y * 2.1), t + 0.12, 0.50)));
	ALBEDO = col;
}
