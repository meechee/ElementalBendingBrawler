shader_type spatial;
render_mode ambient_light_disabled, specular_disabled;
// What lies under the broken rim: dark earth in the joints, and in a few
// places embers that still glow through the cracks. `embers` lists them: x, z,
// how far they reach.

#include "shade.gdshaderinc"

uniform sampler2D brush : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 joint : source_color = vec3(0.150, 0.125, 0.100);
uniform vec3 hot : source_color = vec3(1.000, 0.560, 0.130);
uniform vec3 warm : source_color = vec3(0.820, 0.250, 0.060);
uniform vec3 embers[8];

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 b = texture(brush, world_pos.xz * 0.42).rgb;
	ALBEDO = mix(joint, joint * 1.8, smoothstep(0.45, 0.6, b.r));
	float heat = 0.0;
	for (int i = 0; i < 8; i++) {
		heat = max(heat, 1.0 - distance(world_pos.xz, embers[i].xy) / max(embers[i].z, 0.01));
	}
	// It breathes, a drawing at a time.
	heat += (value_noise(world_pos.xz * 3.0 + DRAWING * 0.06) - 0.5) * 0.35;
	EMISSION = mix(warm, hot, smoothstep(0.30, 0.62, heat)) * smoothstep(0.05, 0.22, heat) * 1.15;
}

void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		DIFFUSE_LIGHT += mix(SHADE, vec3(1.0), sun_edge(ATTENUATION, dot(NORMAL, LIGHT), 0.1));
	} else {
		DIFFUSE_LIGHT += LIGHT_COLOR * flame_pool(ATTENUATION) * 0.02;
	}
}
