shader_type spatial;
render_mode unshaded, cull_front;
// The ink line round a body, drawn twice with different settings:
//
//   the contour  a heavy line, pushed back in depth by `push` metres. Only a
//                shape standing well clear of what is behind it shows it, so
//                the whole figure gets a strong outline, and so does an arm
//                held out in front of the chest, while a strap lying on a
//                shirt does not.
//   the inside   a fine line at the shape's own depth, wherever one part
//                overlaps another.
//
// The width is a real width in metres, so the drawing keeps its weight
// against the figure at any distance, inside limits given in pixels of a
// 1080-line picture. It swells on the side away from the light and thins on
// the lit side, and wavers a little, like a brush pen. COLOR.r is a weight
// set by the model, and COLOR.a says how far a layer is lifted (see
// painted_body.gdshader).

uniform vec3 line_color : source_color = vec3(0.1);
uniform float width_m = 0.0070;
uniform float min_px = 1.6;
uniform float max_px = 9.0;
uniform float push = 0.0;
uniform vec3 key_dir = vec3(0.45, 0.8, 0.4);
uniform float floor_height = 0.0;
// 1 is a brush pen, 0 a line of one width all round.
uniform float swell = 1.0;

float hash(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.x + p.y) * p.z);
}

float waver(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y),
		f.z);
}

void vertex() {
	vec4 at = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec4 clip = PROJECTION_MATRIX * at;
	vec3 n = normalize(MODELVIEW_NORMAL_MATRIX * NORMAL);
	vec3 key = normalize((VIEW_MATRIX * vec4(key_dir, 0.0)).xyz);
	vec2 out_dir = (PROJECTION_MATRIX * vec4(n, 0.0)).xy;
	float len = length(out_dir);
	// Pixels one metre covers at this depth.
	float scale = PROJECTION_MATRIX[1][1] * VIEWPORT_SIZE.y * 0.5 / max(clip.w, 0.05);
	float weight = mix(1.30, 0.62, smoothstep(-0.35, 0.85, dot(n, key))) * (0.78 + 0.44 * waver(CUSTOM0.xyz * 13.0));
	weight = COLOR.r * mix(1.0, weight, swell);
	float unit = VIEWPORT_SIZE.y / 1080.0;
	float px = clamp(width_m * scale * weight, min_px * unit * min(weight, 1.0), max_px * unit);
	vec3 moved = at.xyz;
	if (len > 0.00001 && COLOR.r > 0.001) {
		vec2 shift = out_dir / len * px * 2.0 / VIEWPORT_SIZE * clip.w;
		clip.xy += shift;
		moved.xy += vec2(shift.x / PROJECTION_MATRIX[0][0], shift.y / PROJECTION_MATRIX[1][1]);
	}
	// A lifted layer is thin. Its line counts as a little less near than the
	// layer does, or the line behind it would come through from the back.
	float away = push - (1.0 - COLOR.a) * 0.045;
	// Under a sole the line would sink into the floor. Bring it up to the
	// floor's own depth instead, as if it were drawn on the ground.
	vec3 eye = INV_VIEW_MATRIX[3].xyz;
	float world_y = (INV_VIEW_MATRIX * vec4(moved, 1.0)).y;
	float ground = floor_height + 0.006;
	vec3 deep = moved * (1.0 + away / max(length(moved), 0.05));
	if (away < 0.001 && world_y < ground && eye.y > ground + 0.05) {
		deep = moved * ((eye.y - ground) / max(eye.y - world_y, 0.0001));
	}
	vec4 depth = PROJECTION_MATRIX * vec4(deep, 1.0);
	POSITION = vec4(clip.xy, depth.z / depth.w * clip.w, clip.w);
}

void fragment() {
	ALBEDO = line_color;
}
