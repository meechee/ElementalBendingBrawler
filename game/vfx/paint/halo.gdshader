shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never;
// The warm air round a flame somebody has thrown: a card that faces the eye
// and only adds light, in soft painted rings. It thins out towards the floor,
// so the floor never cuts it off in a line.

uniform vec3 warm : source_color = vec3(1.0, 0.52, 0.16);
uniform float strength = 0.30;

varying float high;

void vertex() {
	vec3 centre = MODEL_MATRIX[3].xyz;
	vec3 at = centre + (INV_VIEW_MATRIX[0].xyz * VERTEX.x + INV_VIEW_MATRIX[1].xyz * VERTEX.y) * length(MODEL_MATRIX[0].xyz);
	high = at.y;
	VERTEX = at;
	MODELVIEW_MATRIX = VIEW_MATRIX;
}

void fragment() {
	float fall = max(0.0, 1.0 - length(UV * 2.0 - 1.0));
	fall = fall * fall * 0.75 + smoothstep(0.45, 0.75, fall) * 0.25;
	ALBEDO = warm * fall * strength * smoothstep(0.0, 1.3, high);
}
