shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled, depth_draw_never;
// A painted sky on a dome: strong blue above, paler towards the rooftops, with
// big heaped clouds that drift.

#include "shade.gdshaderinc"

uniform sampler2D clouds : repeat_enable, filter_linear_mipmap;
uniform sampler2D brush : repeat_enable, filter_linear_mipmap;
uniform vec3 horizon : source_color = vec3(0.720, 0.860, 0.940);
uniform vec3 middle : source_color = vec3(0.470, 0.710, 0.915);
uniform vec3 above : source_color = vec3(0.225, 0.480, 0.830);
uniform vec3 cloud_sun : source_color = vec3(1.0, 0.985, 0.950);
uniform vec3 cloud_shade : source_color = vec3(0.735, 0.805, 0.895);

varying vec3 way;

void vertex() {
	way = VERTEX;
}

void fragment() {
	vec3 d = normalize(way);
	float round_ = atan(d.x, d.z) / TAU;
	float up = asin(clamp(d.y, -1.0, 1.0)) / (PI * 0.5);
	float dab = texture(brush, vec2(round_ * 6.0, up * 3.0)).r - 0.5;
	vec3 col = mix(horizon, middle, smoothstep(0.02, 0.15, up + dab * 0.05));
	col = mix(col, above, smoothstep(0.10, 0.36, up + dab * 0.09));
	float t = TIME * 0.0004;
	// Thin streaks combed out high up.
	vec2 high = vec2(round_ * 2.0 - t * 0.6, 1.0 - (up - 0.10) / 0.62);
	if (high.y > 0.01 && high.y < 0.99) {
		col = mix(col, cloud_sun, smoothstep(0.25, 0.6, texture(clouds, high).b) * 0.55);
	}
	// Two banks of heaped cloud: a far one, low and hazed, and a near one.
	for (int i = 0; i < 2; i++) {
		float k = float(i);
		vec2 at = vec2(round_ * (6.0 - k * 3.0) + t * (1.0 + k) + 0.19 + k * 0.30, 1.0 - (up - 0.005) / (0.15 + k * 0.14));
		if (at.y > 0.01 && at.y < 0.99) {
			vec4 c = texture(clouds, at);
			vec3 paint = mix(cloud_shade, cloud_sun, smoothstep(0.36, 0.50, c.r) * 0.6 + smoothstep(0.60, 0.70, c.r) * 0.4);
			paint = mix(paint, mix(horizon, middle, 0.35), (1.0 - k) * 0.45);
			paint = mix(paint, horizon, smoothstep(0.26, 0.04, up) * 0.5);
			col = mix(col, paint, smoothstep(0.35, 0.6, c.g) * 0.95);
		}
	}
	// Seen only through a joint in the stands: dark, not sky.
	ALBEDO = mix(col, vec3(0.020, 0.018, 0.013), smoothstep(-0.020, -0.035, up));
}
