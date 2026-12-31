shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled, depth_draw_never;
// Wind, painted: a broad band of silk. White runs along it in long streaks,
// sky blue lies between them and lets what is behind show through, a brighter
// line follows either side, and a little light spills over the edge. Towards
// the back it draws out into threads.
//
// UV.x runs along the flow, head to tail, in metres; UV.y round it, 0..1;
// COLOR.r is how much of the tail end has thinned out there.

#include "flow.gdshaderinc"

uniform vec3 main_color : source_color = vec3(0.62, 0.86, 0.94);
uniform vec3 line_color : source_color = vec3(0.97, 0.995, 1.0);
uniform vec3 edge_color : source_color = vec3(0.30, 0.62, 0.78);
// Metres a second the streaks run back along it.
uniform float flow = 12.0;
// 0 whole, 1 gone.
uniform float wear = 0.0;
uniform float seed = 0.0;
// How much of what is behind the blue hides.
uniform float tint = 0.45;
// How many streaks there are across it.
uniform float lanes = 2.6;
// How much of it is white, 0..1.
uniform float white = 0.30;
// Nearer the eye than x it is hardly there, further than y it is whole.
uniform vec2 near_eye = vec2(1.0, 2.6);

varying vec3 runs;

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	runs = path_count < 2 ? vec3(0.0, 0.0, 1.0) : path_run(UV.x);
	runs = (MODELVIEW_MATRIX * vec4(runs, 0.0)).xyz;
	path_bend(VERTEX, NORMAL, UV, UV2, COLOR);
}

void fragment() {
	float now = TIME;
	// Where it is across the band as the eye sees it, -1 to 1.
	vec3 across = cross(runs, VIEW);
	float side = dot(across, across) > 0.0001 ? dot(normalize(NORMAL), normalize(across)) : 0.0;
	float out_to = abs(side);
	float along = UV.x + now * flow;
	// The streaks wander a little from side to side as they go.
	float lane = side * lanes + (noise(vec2(along * 0.35, seed)) - 0.5) * 1.1 + seed;
	float streak = noise(vec2(along * 0.16, lane)) * 0.64 + noise(vec2(along * 0.34 + 9.0, lane * 2.1 + 3.0)) * 0.36;
	// Left to chance a whole band was white for a second at a time, and hid
	// the fighter inside it. There is always blue between two whites.
	// The gaps are of all widths, and drift as they go along.
	float gaps = cos(lane * 4.3 + 1.1 * sin(lane * 1.7 + seed) + 1.2 * noise(vec2(along * 0.22, seed + 5.0)));
	streak = mix(streak, 0.5 + 0.5 * gaps, 0.42);
	// In front of the eye it opens up, so that it never hides the fight.
	float close = 1.0 - smoothstep(near_eye.x, near_eye.y, length(VERTEX));
	// And so it does across the face of whoever it is wound round.
	float across_them = before_them(VERTEX, VIEW_MATRIX);
	float gone = clamp(max(max(wear * 1.05, COLOR.r), max(close * 0.8, across_them * 1.1)), 0.0, 1.0);
	// The band itself, and the light spilling over its edge.
	float width = 0.80 * (1.0 - 0.45 * gone);
	float in_it = 1.0 - smoothstep(width - 0.05, width, out_to);
	float spill = (1.0 - smoothstep(width, 1.0, out_to)) * 0.26 * (1.0 - gone);
	// Threads: where it has thinned out only the strongest streaks are left.
	float left = smoothstep(gone * 0.80 - 0.05, gone * 0.80 + 0.03, streak);
	float bright = smoothstep(0.62 - white * 0.36, 0.69 - white * 0.36, streak);
	// A line down either side, thick and thin.
	float line_at = width - 0.07 - 0.10 * noise(vec2(along * 0.5, sign(side) * 3.0 + seed));
	float rim = smoothstep(line_at - 0.05, line_at, out_to) * step(0.30, noise(vec2(along * 0.28, sign(side) * 7.0 - seed)));
	bright = max(bright, rim);
	// Blue is deepest beside the white.
	vec3 col = mix(edge_color, main_color, smoothstep(0.18, 0.42, streak));
	col = mix(col, line_color, bright);
	float body = mix(tint + 0.22 * (1.0 - smoothstep(0.18, 0.42, streak)), 0.97, bright) * left;
	ALBEDO = mix(main_color, col, in_it);
	// Right before the eye even its white lines are slabs across the picture.
	// The strongest streaks would outlast even a band that is worn out.
	ALPHA = mix(spill, body, in_it) * (1.0 - 0.72 * across_them) * (1.0 - 0.94 * close * close) * (1.0 - smoothstep(0.72, 1.0, wear));
}
