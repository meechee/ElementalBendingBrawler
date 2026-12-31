shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
// A solid body of flame, drawn: orange with a yellow heart, ember red round
// its edge and underneath. It runs to a point, and towards that point it
// splits into tongues. Nothing in it is see-through; it is there or it is
// not, and it goes out by being eaten away from the tip and the sides.
//
// UV.x runs along the flame, tip to root, in metres; UV.y round it, 0..1;
// COLOR.r is how hot it is there: how much of it is heart.

#include "flow.gdshaderinc"

uniform vec3 main_color : source_color = vec3(0.94, 0.48, 0.16);
uniform vec3 core_color : source_color = vec3(1.0, 0.83, 0.28);
uniform vec3 dark_color : source_color = vec3(0.60, 0.18, 0.08);
// Metres a second the tongues run to the tip.
uniform float flow = 9.0;
// 0 burning, 1 out.
uniform float wear = 0.0;
uniform float seed = 0.0;
// The share of the length, from the tip, that is split into tongues.
uniform float licks = 0.55;
// How far the sides swell and pinch, as a share of the thickness.
uniform float swell = 0.55;
// How many tongues there are to a metre: more for a small flame.
uniform float fine = 1.0;

varying float share;
varying vec3 world_up;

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

void vertex() {
	share = UV.x;
	float thick = path_count > 1 ? path_at(UV.x * float(path_count - 1)).w : 0.1;
	path_bend(VERTEX, NORMAL, UV, UV2, COLOR);
	float a = UV.y * TAU;
	float run = (UV.x * 1.5 + now() * flow * 0.8) * fine;
	float bulge = noise(vec2(run, cos(a) * 1.4 + seed)) * 0.6 + noise(vec2(run * 0.8 + 9.0, sin(a) * 1.4 - seed)) * 0.6 - 0.5;
	VERTEX += NORMAL * bulge * swell * thick * smoothstep(1.0, 0.75, share);
	world_up = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
}

void fragment() {
	vec3 n = normalize(NORMAL);
	float up = normalize(world_up).y;
	if (!FRONT_FACING) {
		n = -n;
		up = -up;
	}
	float face = abs(dot(n, VIEW));
	// Round the body and back, so that there is no seam.
	float round_it = abs(UV.y * 2.0 - 1.0);
	float along = (UV.x + now() * flow) * fine;
	float streak = noise(vec2(along * 0.75, round_it * 6.0 + seed)) * 0.66 + noise(vec2(along * 1.9 + 5.0, round_it * 13.0 - seed)) * 0.34;
	// It is eaten from the tip in long fingers, and by its age all over.
	float eaten = (1.0 - smoothstep(0.0, licks, share)) * 0.62 + wear * 1.1 - streak - (face - 0.5) * 0.18;
	if (eaten > 0.0) {
		discard;
	}
	// Looked at end on, all of it is edge; the tongues then carry the colour.
	float heat = 0.30 + face * 0.50 + COLOR.r * 0.50 + (streak - 0.5) * 1.5 - wear * 0.8 - (1.0 - smoothstep(0.0, 0.6, share)) * 0.25;
	vec3 col = main_color;
	col = mix(col, mix(main_color, core_color, 0.45), step(0.80, heat));
	col = mix(col, core_color, step(0.98, heat));
	// Ember red: the drawn edge, the underside and wherever it is about to go.
	float rim = max(1.0 - step(0.03 + 0.22 * (1.0 - streak), face), step(-0.06, eaten));
	rim = max(rim, step(up + (streak - 0.5) * 0.9, -0.74));
	col = mix(col, dark_color, rim);
	ALBEDO = col;
}
