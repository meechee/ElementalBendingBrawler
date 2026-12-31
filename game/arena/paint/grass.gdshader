shader_type spatial;
render_mode ambient_light_disabled, specular_disabled, cull_disabled;
// Blades at the foot of the wall. UV2.x is how far up the blade.

#include "shade.gdshaderinc"

uniform vec3 root : source_color = vec3(0.440, 0.440, 0.270);
uniform vec3 tip : source_color = vec3(0.700, 0.665, 0.400);

void vertex() {
	float t = DRAWING / 12.0;
	VERTEX.x += sin(t * 1.9 + UV2.y * 40.0) * 0.035 * UV2.x * UV2.x;
}

void fragment() {
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	ALBEDO = mix(root, tip, smoothstep(0.1, 0.6, UV2.x * 0.7 + COLOR.r * 0.35));
}

void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		DIFFUSE_LIGHT += mix(SHADE_TINT * SHADE_TINT, vec3(1.0), smoothstep(0.42, 0.58, ATTENUATION));
	}
}
