shader_type spatial;
render_mode unshaded, cull_front;
// Inverted hull line. The shell is pushed out in screen space, so the line
// keeps the same width in pixels however far the camera is or however it
// zooms. Width is authored for 1080p and scales with the window.
//
// Where a shape stands on the floor, pushing the shell out pushes its bottom
// rim under the floor, and the line used to stop at the foot. Those few
// pixels are now drawn at the depth of the floor itself, as if the line were
// painted on the ground, so the contact line shows and anything standing in
// front still covers it. A shape sunk into the ground (a boulder) keeps its
// buried part buried: only shells whose own vertices rest on or above the
// floor are lifted.

// The arena's rim opens up round a camera that backs into it, lines and all.
#include "res://game/arena/paint/opening.gdshaderinc"

uniform vec3 line_color : source_color = vec3(0.1);
uniform float width_px = 3.0;
// 1 for scenery: its lines get finer with distance, as a painter's do.
uniform float thins = 0.0;
// Height of the floor the shape stands on, in world space.
uniform float floor_height = 0.0;

varying float rests_on_floor;
// Where the pushed vertex really is, in view space. The built-in VERTEX in
// fragment() still describes the shape before the push.
varying vec3 pushed_view;

void vertex() {
	rests_on_floor = step(floor_height - 0.02, (MODEL_MATRIX * vec4(VERTEX, 1.0)).y);
	vec4 view_pos = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec4 clip = PROJECTION_MATRIX * view_pos;
	pushed_view = view_pos.xyz;
	vec3 n_view = MODELVIEW_NORMAL_MATRIX * NORMAL;
	vec2 n_clip = (PROJECTION_MATRIX * vec4(n_view, 0.0)).xy;
	float len = length(n_clip);
	if (len > 0.00001) {
		float px = width_px * VIEWPORT_SIZE.y / 1080.0 * mix(1.0, 0.35, thins * smoothstep(8.0, 36.0, -view_pos.z));
		vec2 push = n_clip / len * px * 2.0 / VIEWPORT_SIZE * clip.w;
		clip.xy += push;
		pushed_view.xy += vec2(push.x / PROJECTION_MATRIX[0][0], push.y / PROJECTION_MATRIX[1][1]);
	}
	POSITION = clip;
}

void fragment() {
	// Lines go a good way before the stone does: with the face turned away
	// from the camera the shell behind it would show as a black slab.
	if (opens > 0.5 && opening(opens_at((INV_VIEW_MATRIX * vec4(pushed_view, 1.0)).xyz, MODEL_MATRIX[3].xyz), CAMERA_POSITION_WORLD) > -7.0) {
		discard;
	}
	ALBEDO = line_color;
	float depth = FRAGCOORD.z;
	float ground = floor_height + 0.004;
	float eye_y = INV_VIEW_MATRIX[3].y;
	float world_y = (INV_VIEW_MATRIX * vec4(pushed_view, 1.0)).y;
	if (rests_on_floor > 0.999 && world_y < ground && eye_y > ground + 0.05) {
		// Slide back along the line of sight to where it meets the floor.
		vec4 lifted = PROJECTION_MATRIX * vec4(pushed_view * ((eye_y - ground) / (eye_y - world_y)), 1.0);
		depth = lifted.z / lifted.w;
	}
	DEPTH = depth;
}
