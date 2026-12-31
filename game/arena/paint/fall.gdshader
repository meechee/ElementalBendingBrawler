shader_type spatial;
render_mode ambient_light_disabled, specular_disabled, cull_disabled, depth_draw_opaque;
// Water leaving a sluice: strands with gaps between them, drawn new twelve
// times a second. UV.x across (metres), UV.y down (0 at the lip, 1 at the
// floor). COLOR.r is 1 for the sheet, 0 for the wet fan it leaves below.

#include "shade.gdshaderinc"

uniform sampler2D brush : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 deep : source_color = vec3(0.480, 0.675, 0.715);
uniform vec3 pale : source_color = vec3(0.735, 0.865, 0.860);
uniform vec3 foam : source_color = vec3(0.930, 0.975, 0.945);

void fragment() {
	float t = DRAWING / 12.0;
	float speed = mix(0.35, 0.95, COLOR.r);
	// The brush strokes run level in the texture, so it is turned to fall.
	vec3 s = texture(brush, vec2(UV.y * 0.40 - t * speed, UV.x * 0.33 + 0.13)).rgb;
	vec3 q = texture(brush, vec2(UV.y * 0.62 - t * speed * 1.4, UV.x * 0.61 + 0.57)).rgb;
	vec3 col = mix(deep, pale, smoothstep(0.38, 0.52, s.r));
	col = mix(col, foam, smoothstep(0.35, 0.6, q.g));
	col = mix(col, foam, smoothstep(0.72, 1.0, UV.y + (q.r - 0.5) * 0.4) * COLOR.r);
	float side = UV2.x;
	float gaps = smoothstep(0.18, 0.30, s.r + (1.0 - UV.y) * 0.45 + side * 0.4 - 0.2);
	float a = smoothstep(0.0, 0.16, side + (q.r - 0.5) * 0.22) * mix(1.0, gaps, COLOR.r);
	ALPHA = a * mix(0.62, 0.94, COLOR.r) * COLOR.a;
	ALBEDO = col;
}

void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		DIFFUSE_LIGHT += mix(vec3(0.62, 0.66, 0.72), vec3(1.0), smoothstep(0.42, 0.58, ATTENUATION));
	}
}
