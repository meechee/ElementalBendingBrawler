shader_type spatial;
render_mode ambient_light_disabled, specular_disabled;
// What lies under the broken rim: dark earth in the joints, and in a few
// places embers that still glow through the cracks. `embers` lists them: x, z,
// how far they reach. Behind the wall's face it is only the dark under the
// stands, seen when they open up round a camera.

#include "shade.gdshaderinc"
#include "opening.gdshaderinc"

uniform sampler2D brush : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 joint : source_color = vec3(0.150, 0.125, 0.100);
uniform vec3 hot : source_color = vec3(1.000, 0.560, 0.130);
uniform vec3 warm : source_color = vec3(0.820, 0.250, 0.060);
uniform vec3 embers[8];

varying vec3 world_pos;
varying float under;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

// The walk goes on under the stands: big flagstones laid in rings, seen only
// when the stands open up round a camera. It has to be a place and not a hole,
// so it is paved and lit like the walk in the wall's shadow, and only far in
// under the seats does it go dark.
vec3 paving(vec2 at, vec3 b) {
	float out_ = length(at);
	float ring = (out_ - 18.42) / 1.55;
	float row = floor(ring);
	float stones = floor(6.2832 * (19.2 + row * 1.55) / 2.3);
	float round_ = (atan(at.x, at.y) / 6.2832 + 0.5) * stones + fract(sin(row * 12.99) * 43758.5);
	vec2 id = vec2(floor(round_), row);
	vec2 in_stone = min(fract(vec2(round_, ring)), 1.0 - fract(vec2(round_, ring))) * vec2(2.3, 1.55);
	float edge = min(in_stone.x, in_stone.y) + (b.r - 0.5) * 0.10;
	float own = fract(sin(dot(id, vec2(127.1, 311.7))) * 43758.5);
	vec3 col = mix(vec3(0.200, 0.190, 0.085), vec3(0.330, 0.300, 0.135), own);
	col *= 0.86 + 0.24 * smoothstep(0.42, 0.52, b.g) + 0.22 * smoothstep(0.52, 0.60, texture(brush, at * 0.13).b);
	col = mix(joint * 0.42, col, smoothstep(0.012, 0.040, edge));
	return mix(col, UNDER_SEATS * 2.6, smoothstep(22.0, 27.0, out_ + (b.g - 0.5) * 1.6));
}

void fragment() {
	vec3 b = texture(brush, world_pos.xz * 0.42).rgb;
	under = step(18.42, length(world_pos.xz));
	ALBEDO = mix(joint, joint * 1.8, smoothstep(0.45, 0.6, b.r));
	if (under > 0.5) {
		ALBEDO = paving(world_pos.xz, b);
	}
	float heat = 0.0;
	for (int i = 0; i < 8; i++) {
		heat = max(heat, 1.0 - distance(world_pos.xz, embers[i].xy) / max(embers[i].z * 1.9, 0.01));
	}
	heat *= 1.0 - under;
	// Elsewhere a joint here and there is still warm.
	heat = max(heat, smoothstep(0.62, 0.80, value_noise(world_pos.xz * 0.9)) * 0.34 * (1.0 - under));
	// It breathes, a drawing at a time.
	heat += (value_noise(world_pos.xz * 3.0 + DRAWING * 0.06) - 0.5) * 0.35 * (1.0 - under);
	EMISSION = mix(warm, hot, smoothstep(0.30, 0.62, heat)) * smoothstep(0.05, 0.22, heat) * 1.7;
}

void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		DIFFUSE_LIGHT += mix(SHADE, vec3(1.0), sun_edge(ATTENUATION, dot(NORMAL, LIGHT), 0.1) * (1.0 - under));
	} else if (under < 0.5) {
		DIFFUSE_LIGHT += LIGHT_COLOR * flame_pool(ATTENUATION) * 0.02;
	}
}
