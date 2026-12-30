shader_type spatial;
render_mode unshaded, cull_front;
// Inverted hull line. The shell is pushed out in screen space, so the line
// keeps the same width in pixels however far the camera is or however it
// zooms. Width is authored for 1080p and scales with the window.

uniform vec3 line_color : source_color = vec3(0.1);
uniform float width_px = 3.0;

void vertex() {
	vec4 clip = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(VERTEX, 1.0));
	vec3 n_view = MODELVIEW_NORMAL_MATRIX * NORMAL;
	vec2 n_clip = (PROJECTION_MATRIX * vec4(n_view, 0.0)).xy;
	float len = length(n_clip);
	if (len > 0.00001) {
		float px = width_px * VIEWPORT_SIZE.y / 1080.0;
		clip.xy += n_clip / len * px * 2.0 / VIEWPORT_SIZE * clip.w;
	}
	POSITION = clip;
}

void fragment() {
	ALBEDO = line_color;
}
