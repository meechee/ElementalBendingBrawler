shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled, depth_draw_never;
// A painted sky on a dome: cream at the horizon, pale blue above, brushed
// clouds that drift, and the dry shores of the Basin far off.

#include "shade.gdshaderinc"

uniform sampler2D clouds : repeat_enable, filter_linear_mipmap;
uniform sampler2D brush : repeat_enable, filter_linear_mipmap;
uniform vec3 horizon : source_color = vec3(0.985, 0.915, 0.745);
uniform vec3 middle : source_color = vec3(0.800, 0.890, 0.880);
uniform vec3 above : source_color = vec3(0.500, 0.720, 0.820);
uniform vec3 cloud_sun : source_color = vec3(1.0, 0.975, 0.900);
uniform vec3 cloud_shade : source_color = vec3(0.855, 0.835, 0.800);
uniform vec3 shore_far : source_color = vec3(0.850, 0.825, 0.760);
uniform vec3 shore_near : source_color = vec3(0.775, 0.735, 0.640);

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
	col = mix(col, above, smoothstep(0.12, 0.50, up + dab * 0.09));
	// Two banks of cloud at different heights and speeds.
	float t = TIME * 0.0004;
	for (int i = 0; i < 2; i++) {
		float k = float(i);
		vec2 at = vec2(round_ * (2.0 + k) + t * (1.0 + k) + k * 0.37, 1.0 - (up - 0.02 - k * 0.10) / (0.42 + k * 0.10));
		if (at.y > 0.01 && at.y < 0.99) {
			vec4 c = texture(clouds, at);
			float there = smoothstep(0.35, 0.6, c.g) * mix(0.92, 0.45, k);
			vec3 paint = mix(cloud_shade, cloud_sun, smoothstep(0.32, 0.62, c.r));
			paint = mix(paint, horizon, smoothstep(0.30, 0.05, up) * 0.55);
			col = mix(col, paint, there);
		}
	}
	// Terraced cliffs where the sea used to end.
	for (int i = 0; i < 2; i++) {
		float k = float(i);
		float x = round_ * (46.0 + k * 30.0) + k * 9.0;
		float n = value_noise(vec2(x, 2.0 + k)) * 0.6 + value_noise(vec2(x * 2.7, 7.0)) * 0.25;
		float top = (floor(n * 5.0) + smoothstep(0.75, 1.0, fract(n * 5.0))) / 5.0 * (0.085 - k * 0.030) + 0.030 - k * 0.012;
		vec3 land = mix(shore_far, shore_near, k);
		land = mix(land, land * 1.06, smoothstep(0.02, 0.10, dab));
		col = mix(col, land, 1.0 - smoothstep(top - 0.002, top + 0.002, up));
	}
	ALBEDO = col;
}
