shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;
// A body of flame, drawn: a heart so hot it is nearly white, yellow round
// that, orange, and a thin ember-red line at the very edge. Its sides are
// tongues that peel off, lean the way it runs and hook over at their tips,
// and every colour inside follows the same outline. Nothing in it is
// see-through; it is there or it is not.
//
// UV.x runs along the flame, tip to root, in metres; UV.y round it, 0..1;
// COLOR.r is how hot it is there: how much of it is heart.

#include "flow.gdshaderinc"

uniform vec3 main_color : source_color = vec3(0.94, 0.48, 0.16);
uniform vec3 core_color : source_color = vec3(1.0, 0.83, 0.28);
uniform vec3 dark_color : source_color = vec3(0.60, 0.18, 0.08);
uniform vec3 hot_color : source_color = vec3(1.0, 0.96, 0.76);
// Metres a second the tongues run to the tip.
uniform float flow = 9.0;
// 0 burning, 1 out.
uniform float wear = 0.0;
uniform float seed = 0.0;
// The share of the length, from the tip, that is all tongues and no body.
uniform float licks = 0.55;
// How far the sides swell and pinch, as a share of the thickness.
uniform float swell = 0.30;
// How many tongues there are to a metre: more for a small flame.
uniform float fine = 1.0;

varying float share;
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

// Twenty pictures a second, like every other drawn effect.
float now() {
	return floor(TIME * 20.0) / 20.0;
}

// How far out the edge is at `at` tongues along on this side, for a point
// `out_to` of the way out. Further out is further on, so each hooks over.
float edge(float at, float out_to, float which, float inner) {
	float p = at + out_to * out_to * 0.85;
	float n = floor(p);
	float f = fract(p);
	float tall = 0.20 + 0.80 * hash(vec2(n, which));
	// Steep at the front of a tongue, a long hollow curve behind it.
	return inner + (1.0 - inner) * tall * pow(1.0 - f, 1.7) * smoothstep(0.0, 0.07, f);
}

void vertex() {
	share = UV.x;
	float thick = path_count > 1 ? path_at(UV.x * float(path_count - 1)).w : 0.1;
	runs = path_count < 2 ? vec3(0.0, 0.0, 1.0) : path_run(UV.x);
	runs = (MODELVIEW_MATRIX * vec4(runs, 0.0)).xyz;
	path_bend(VERTEX, NORMAL, UV, UV2, COLOR);
	float a = UV.y * TAU;
	float run = (UV.x * 1.5 + now() * flow * 0.8) * fine;
	float bulge = noise(vec2(run, cos(a) * 1.4 + seed)) * 0.6 + noise(vec2(run * 0.8 + 9.0, sin(a) * 1.4 - seed)) * 0.6 - 0.35;
	// Room for the tongues outside the body they peel off.
	VERTEX += NORMAL * (0.32 + bulge * swell) * thick * smoothstep(1.0, 0.75, share);
}

void fragment() {
	// Where it is across the flame as the eye sees it, -1 to 1.
	vec3 across = cross(runs, VIEW);
	float side = dot(across, across) > 0.0001 ? dot(normalize(NORMAL), normalize(across)) : 0.0;
	float along = (UV.x + now() * flow) * fine;
	// The whole of it wanders from side to side as it runs.
	side += (noise(vec2(along * 0.8, seed)) - 0.5) * 0.42 * (1.0 - share);
	float out_to = abs(side);
	float which = side > 0.0 ? seed + 3.0 : seed + 11.0;
	float body = mix(0.10, 0.52, smoothstep(0.0, licks, share));
	// No two tongues are the same length, or it reads as the teeth of a saw.
	float at = along * 0.95 + (noise(vec2(along * 0.75, which)) - 0.5) * 1.5 + (side > 0.0 ? 0.0 : 0.47);
	float streak = noise(vec2(along * 0.7, side * 2.2 + seed)) * 0.62 + noise(vec2(along * 1.7 + 5.0, side * 4.6 - seed)) * 0.38;
	// How deep inside the flame this is: 0 at its edge.
	float deep = edge(at, out_to, which, body) - out_to;
	// Going out it thins from the sides and opens in holes.
	// Right before the eye it goes out the same way, or it is a wall of it.
	float worn = max(wear, 1.0 - smoothstep(0.7, 1.7, length(VERTEX)));
	deep -= worn * 0.62 + max(worn * 1.25 - 0.28 - streak, 0.0) * 1.6;
	if (deep < 0.0) {
		discard;
	}
	float heat = deep + (streak - 0.5) * 0.34 + COLOR.r * 0.34 * smoothstep(0.0, 0.18, deep) - 0.16 * (1.0 - share) - worn * 0.20;
	vec3 col = mix(dark_color, main_color, smoothstep(0.035, 0.060, deep + (streak - 0.5) * 0.05));
	col = mix(col, mix(main_color, core_color, 0.50), smoothstep(0.20, 0.23, heat));
	col = mix(col, core_color, smoothstep(0.34, 0.37, heat));
	col = mix(col, hot_color, smoothstep(0.58, 0.62, heat));
	ALBEDO = col;
}
