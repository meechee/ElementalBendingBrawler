shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
// A mark drawn on a body: an ink stroke, a fold's shadow, an eye. Flat colour,
// no light. It is brought a few millimetres towards the camera in depth only,
// so it always wins against the surface it lies on and never floats.

uniform vec3 color : source_color = vec3(0.1);
uniform float pull = 0.008;
uniform vec3 flash_color : source_color = vec3(1.0);
uniform float flash = 0.0;

void vertex() {
	vec4 at = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec4 clip = PROJECTION_MATRIX * at;
	vec4 near = PROJECTION_MATRIX * vec4(at.xyz * (1.0 - pull / max(length(at.xyz), 0.05)), 1.0);
	POSITION = vec4(clip.xy, near.z / near.w * clip.w, clip.w);
}

void fragment() {
	ALBEDO = mix(color, flash_color, flash);
}
