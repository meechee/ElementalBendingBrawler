shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never;
// The warm air round a fire: a card that faces the camera and only ever adds
// light. It falls off in soft painted rings and beats a little on the drawing
// clock. Fire is the one thing in the game that glows.

#include "shade.gdshaderinc"
#include "opening.gdshaderinc"

uniform vec3 warm : source_color = vec3(1.000, 0.520, 0.160);
uniform float strength = 0.30;
uniform float seed = 0.0;
uniform float flare = 0.0;

varying float height;

void vertex() {
	vec3 centre = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float size = length(MODEL_MATRIX[0].xyz) * (1.0 + flare * 0.35);
	size *= smoothstep(0.3, 1.0, -opening(centre, CAMERA_POSITION_WORLD));
	VERTEX = centre + (INV_VIEW_MATRIX[0].xyz * VERTEX.x + INV_VIEW_MATRIX[1].xyz * VERTEX.y) * size;
	height = VERTEX.y;
	MODELVIEW_MATRIX = VIEW_MATRIX;
}

void fragment() {
	float d = length(UV * 2.0 - 1.0);
	float beat = 0.92 + 0.08 * sin(DRAWING * 1.9 + seed * 3.0) + 0.06 * sin(DRAWING * 0.7 + seed);
	float fall = max(0.0, 1.0 - d / beat);
	fall = fall * fall * 0.75 + smoothstep(0.45, 0.75, fall) * 0.25;
	// It dies out just over the floor, or the floor would cut it off in a line.
	fall *= smoothstep(0.0, 0.4, height);
	ALBEDO = warm * fall * strength * (1.0 + flare * 0.7);
}
