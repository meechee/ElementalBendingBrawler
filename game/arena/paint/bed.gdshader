shader_type spatial;
render_mode ambient_light_disabled, specular_disabled;
// What lies between the paving stones: packed sand, darker in the joints'
// shade, with moss where it stays damp. Sits just under the stones.

#include "shade.gdshaderinc"

uniform sampler2D brush : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 joint : source_color = vec3(0.555, 0.455, 0.365);
uniform vec3 sand : source_color = vec3(0.790, 0.665, 0.485);
uniform vec3 moss : source_color = vec3(0.60, 0.60, 0.37);

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 b = texture(brush, world_pos.xz * 0.42).rgb;
	vec3 wide = texture(brush, world_pos.xz * 0.06).rgb;
	float r = length(world_pos.xz);
	vec3 col = mix(joint, joint * 1.22, smoothstep(0.45, 0.6, b.r));
	// The broken verge at the foot of the wall is open sand.
	float verge = smoothstep(17.2, 17.3, r);
	col = mix(col, mix(sand * 0.86, sand, smoothstep(0.42, 0.55, b.r)), verge);
	float leaf = smoothstep(0.60, 0.66, wide.r * 0.75 + b.r * 0.3 + verge * 0.06);
	col = mix(col, moss * mix(0.78, 1.0, smoothstep(0.4, 0.6, b.r)), leaf * 0.85);
	ALBEDO = col;
}

void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		DIFFUSE_LIGHT += mix(SHADE_TINT * SHADE_TINT, vec3(1.0), sun_edge(ATTENUATION, dot(NORMAL, LIGHT), 0.1));
	} else {
		DIFFUSE_LIGHT += LIGHT_COLOR * flame_bands(ATTENUATION) * 0.016;
	}
}
