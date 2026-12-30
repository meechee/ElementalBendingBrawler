shader_type spatial;
render_mode ambient_light_disabled, specular_disabled;
// Two-tone cel shading: a base colour and a painted shadow colour with a hard
// edge between them. The sun only decides which side of the edge a pixel is
// on; it never tints or dims the palette, so colours stay exactly as picked.

uniform vec3 base_color : source_color = vec3(0.8);
uniform vec3 shadow_color : source_color = vec3(0.4);
uniform float band_edge = 0.05;
uniform float band_soft = 0.012;
// World-space direction towards this object's own key light. Zero = use the sun.
uniform vec3 key_dir = vec3(0.0);
uniform vec3 rim_color : source_color = vec3(1.0);
uniform float rim_width = 0.0;
uniform vec3 flash_color : source_color = vec3(1.0);
uniform float flash = 0.0;

varying vec3 key_view;

void vertex() {
	key_view = (VIEW_MATRIX * vec4(key_dir, 0.0)).xyz;
}

void fragment() {
	ALBEDO = vec3(1.0);
	float rim = step(1.0 - rim_width, 1.0 - dot(NORMAL, VIEW)) * step(0.001, rim_width);
	EMISSION = rim_color * rim * 0.35 * (1.0 - flash);
}

void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		vec3 l = dot(key_view, key_view) > 0.0001 ? normalize(key_view) : LIGHT;
		float lit = smoothstep(band_edge - band_soft, band_edge + band_soft, dot(NORMAL, l));
		lit *= smoothstep(0.42, 0.58, ATTENUATION);
		DIFFUSE_LIGHT += mix(mix(shadow_color, base_color, lit), flash_color, flash);
	} else {
		// Element effects light what is near them, in one stepped band.
		float near = step(0.12, ATTENUATION * max(dot(NORMAL, LIGHT), 0.0));
		DIFFUSE_LIGHT += LIGHT_COLOR * base_color * near * 0.12;
	}
}
