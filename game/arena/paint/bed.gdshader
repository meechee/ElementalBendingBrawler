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

void fragment() {
	vec3 b = texture(brush, world_pos.xz * 0.42).rgb;
	under = step(18.42, length(world_pos.xz));
	ALBEDO = mix(joint, joint * 1.8, smoothstep(0.45, 0.6, b.r));
	if (under > 0.5) {
		// Trodden earth in broad dabs, lightest by the ring, where the day
		// still comes in under the wall. It is a place and not a hole.
		float in_day = 1.0 - smoothstep(18.4, 22.5, length(world_pos.xz) + (b.g - 0.5) * 1.6);
		vec3 wide = texture(brush, world_pos.xz * 0.11 + 0.4).rgb;
		vec3 earth = mix(UNDER_SEATS * 2.6, joint * 1.9, in_day);
		ALBEDO = earth * (0.78 + 0.34 * smoothstep(0.40, 0.52, b.r) + 0.42 * smoothstep(0.50, 0.60, wide.r));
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
