shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled, depth_draw_never;
// Wind, drawn: near-white lines that run along the flow, a pale tint between
// them that everything behind shows through, and a slate-blue edge. It has no
// inside. It thins out towards the back, and breaks up line by line.
//
// UV.x runs along the flow, head to tail, in metres; UV.y round it, 0..1;
// COLOR.r is how much of the tail end has thinned out there.

#include "flow.gdshaderinc"

uniform vec3 main_color : source_color = vec3(0.74, 0.89, 0.93);
uniform vec3 line_color : source_color = vec3(0.95, 0.98, 0.99);
uniform vec3 edge_color : source_color = vec3(0.44, 0.59, 0.67);
// Metres a second the lines run back along it.
uniform float flow = 12.0;
// 0 whole, 1 gone.
uniform float wear = 0.0;
uniform float seed = 0.0;
// How much of what is behind the tint hides.
uniform float tint = 0.30;
// How many hairs there are across it.
uniform float lanes = 4.0;
// How much of it is line, 0..1.
uniform float white = 0.52;
// How wide the drawn edge is, as a share of the width.
uniform float edge = 0.13;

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
	path_bend(VERTEX, NORMAL, UV, UV2, COLOR);
}

void fragment() {
	float face = abs(dot(normalize(NORMAL), VIEW));
	// Twenty pictures a second, like every other drawn effect.
	float now = floor(TIME * 20.0) / 20.0;
	// Where it is across the ribbon, -1 to 1: the same on its upper side as
	// on its lower.
	float side = cos(UV.y * TAU);
	float along = UV.x + now * flow;
	// Hairs that run with it, as a dry brush leaves them.
	float hair = noise(vec2(along * 0.30, side * lanes + seed)) * 0.72 + noise(vec2(along * 0.9 + 4.0, side * lanes * 2.3 - seed)) * 0.28;
	// Right in front of the eye it opens up, so that it never hides the fight.
	float close = 1.0 - smoothstep(1.2, 3.6, length(VERTEX));
	float gone = max(max(wear * 1.1, COLOR.r), close * 0.95);
	if (hair < gone * 0.85) {
		discard;
	}
	float drawn = step(1.0 - white, hair);
	// The edge is drawn down both sides, thick and thin, and comes and goes
	// towards the back.
	float width = edge * (0.4 + 1.2 * noise(vec2(along * 0.8, side * 2.0 + seed * 2.0)));
	float rim = max(step(1.0 - width, abs(side)) * step(face, 0.45), step(face, 0.09)) * step(gone * 1.3, hair + 0.12);
	vec3 col = mix(main_color, line_color, drawn);
	col = mix(col, edge_color, rim);
	ALBEDO = col;
	ALPHA = max(max(drawn * 0.97, rim * 0.92), tint * (1.0 - gone));
}
