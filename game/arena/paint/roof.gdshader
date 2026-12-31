shader_type spatial;
render_mode ambient_light_disabled, specular_disabled;
// Glazed roof tiles in rows that run down the slope. UV is metres along the
// eave and metres up the slope from it. Far away the rows melt into one tone
// instead of shimmering.

#include "shade.gdshaderinc"

uniform sampler2D brush : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 deep : source_color = vec3(0.105, 0.215, 0.190);
uniform vec3 glaze : source_color = vec3(0.180, 0.345, 0.290);
uniform vec3 shine : source_color = vec3(0.350, 0.510, 0.420);
uniform vec3 worn : source_color = vec3(0.560, 0.560, 0.400);
uniform float row = 0.36;
uniform float tile_long = 0.62;
uniform float haze_from = 20.0;
uniform float haze_to = 80.0;
uniform float haze_most = 0.14;

varying float far;

void vertex() {
	far = clamp((length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz) - haze_from) / (haze_to - haze_from), 0.0, 1.0);
}

void fragment() {
	vec3 b = texture(brush, UV * vec2(0.10, 0.16) + UV2.y).rgb;
	vec3 fine = texture(brush, UV.yx * vec2(0.5, 0.6)).rgb;
	float x = UV.x / row;
	float across = fract(x);
	float number = floor(x);
	float blur = fwidth(x);
	float fade = 1.0 - smoothstep(0.25, 0.6, blur);
	float tone = b.r + (hash1(number) - 0.5) * 0.22 * fade;
	vec3 col = mix(deep, glaze, smoothstep(0.26, 0.40, tone));
	col = mix(col, shine, smoothstep(0.62, 0.72, tone) * 0.55);
	// Weather has taken the glaze off along the eave.
	col = mix(col, worn, smoothstep(0.9, 0.1, UV.y + (b.r - 0.5) * 1.6) * 0.42);
	// Each row is a half pipe: a lit shoulder and a dark channel.
	float channel = smoothstep(0.30, 0.44, abs(across - 0.5));
	float shoulder = smoothstep(0.10, 0.0, abs(across - 0.34));
	col = mix(col, deep * 0.55, mix(0.30, channel, fade) * 0.85);
	col = mix(col, shine, shoulder * fade * 0.45);
	// The lip of each tile over the next.
	float down = UV.y / tile_long + hash1(number) * 0.3;
	float lip = smoothstep(0.12, 0.02, fract(down)) * (1.0 - smoothstep(0.2, 0.5, fwidth(down)));
	col = mix(col, deep * 0.6, lip * fade * 0.55);
	ALBEDO = mix(col, HAZE_COLOR * HAZE_COLOR, far * haze_most);
}

void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		float facing = dot(NORMAL, LIGHT);
		float sun = smoothstep(0.42, 0.58, ATTENUATION) * smoothstep(0.26, 0.32, facing);
		DIFFUSE_LIGHT += mix(SHADE * vec3(1.0, 1.12, 1.2), vec3(mix(0.88, 1.06, smoothstep(0.66, 0.70, facing))), sun);
	}
}
