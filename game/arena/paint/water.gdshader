shader_type spatial;
render_mode ambient_light_disabled, specular_disabled;
// The channel: flat painted water, long pale strokes carried round with the
// flow, a dark lip where the kerb hangs over it and a broken line of foam.
// UV.x runs along the flow in metres, UV.y across it from 0 to 1.

#include "shade.gdshaderinc"

uniform sampler2D brush : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 deep : source_color = vec3(0.335, 0.515, 0.565);
uniform vec3 body : source_color = vec3(0.455, 0.645, 0.670);
uniform vec3 pale : source_color = vec3(0.650, 0.790, 0.775);
uniform vec3 foam : source_color = vec3(0.900, 0.955, 0.920);
uniform float flow = 0.55;
uniform float kerb_width = 1.1;
// Rings on the water: xy where, z how old (0 to 1), w how big. Set by the game.
uniform vec4 ripples[12];

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float t = DRAWING / 12.0;
	vec2 p = vec2(UV.x, UV.y * kerb_width);
	// The middle runs faster than the edges.
	float quick = 1.0 - abs(UV.y - 0.5) * 0.5;
	vec3 a = texture(brush, vec2(p.x * 0.16 - t * flow * 0.16, p.y * 0.62)).rgb;
	vec3 c = texture(brush, vec2(p.x * 0.23 - t * flow * 0.30 * quick, p.y * 0.9 + 0.4)).rgb;
	vec3 col = mix(deep, body, smoothstep(0.30, 0.42, a.r + 0.08));
	col = mix(col, pale, smoothstep(0.62, 0.72, a.r * 0.6 + c.r * 0.45));
	col = mix(col, foam, smoothstep(0.62, 0.80, c.g) * smoothstep(0.42, 0.62, a.r) * 0.75);

	float edge = min(UV.y, 1.0 - UV.y) * kerb_width;
	float wobble = (c.r - 0.5) * 0.10;
	col = mix(col, deep * 0.62, 1.0 - smoothstep(0.05, 0.09, edge));
	float line = smoothstep(0.09, 0.115, edge + wobble) * (1.0 - smoothstep(0.135, 0.165, edge + wobble));
	col = mix(col, foam, line * step(0.42, a.r) * 0.85);

	for (int i = 0; i < 12; i++) {
		vec4 k = ripples[i];
		if (k.w <= 0.0) {
			continue;
		}
		float d = length(world_pos.xz - k.xy);
		float at = mix(0.12, k.w, k.z);
		float ring = 1.0 - smoothstep(0.03, 0.055, abs(d - at + (c.r - 0.5) * 0.08));
		ring += 0.7 * (1.0 - smoothstep(0.02, 0.04, abs(d - at * 0.55 + (a.r - 0.5) * 0.06)));
		col = mix(col, foam, clamp(ring, 0.0, 1.0) * (1.0 - k.z) * 0.9);
	}
	ALBEDO = col;
}

void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		DIFFUSE_LIGHT += mix(SHADE_TINT * SHADE_TINT * vec3(1.25, 1.35, 1.35), vec3(1.0), sun_edge(ATTENUATION, dot(NORMAL, LIGHT), 0.1));
	} else {
		DIFFUSE_LIGHT += LIGHT_COLOR * flame_bands(ATTENUATION) * 0.02;
	}
}
