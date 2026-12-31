shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
// A drawn flame on a card that turns to the camera: ragged tongues in three
// flat colours, redrawn twelve times a second: ember red at the rim, orange,
// yellow and a nearly white heart. `flare` makes it leap for a big moment.

#include "shade.gdshaderinc"
#include "opening.gdshaderinc"

uniform vec3 skin : source_color = vec3(0.970, 0.480, 0.130);
uniform vec3 flesh : source_color = vec3(1.000, 0.760, 0.230);
uniform vec3 heart : source_color = vec3(1.000, 0.960, 0.700);
uniform vec3 rim : source_color = vec3(0.830, 0.300, 0.100);
uniform float seed = 0.0;
uniform float flare = 0.0;

void vertex() {
	// Stand upright, turn about the vertical only.
	vec3 eye = CAMERA_POSITION_WORLD - (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec2 f = normalize(eye.xz + vec2(0.0001, 0.0));
	mat4 turn = mat4(vec4(f.y, 0.0, -f.x, 0.0), vec4(0.0, 1.0, 0.0, 0.0), vec4(f.x, 0.0, f.y, 0.0), MODEL_MATRIX[3]);
	VERTEX.y *= 1.0 + flare * 0.7;
	VERTEX.x *= (1.0 + flare * 0.25) * length(MODEL_MATRIX[0].xyz);
	VERTEX.y *= length(MODEL_MATRIX[1].xyz);
	VERTEX *= smoothstep(0.3, 1.0, -opening(MODEL_MATRIX[3].xyz + vec3(0.0, 0.8, 0.0), CAMERA_POSITION_WORLD));
	MODELVIEW_MATRIX = VIEW_MATRIX * turn;
}

// How far inside the flame a spot is. A few round-bellied tongues, each
// leaning its own way and drawn out to a hooked point, joined at the foot.
float tongue(vec2 p, float at, float tall, float fat, float t, float id) {
	float y = p.y / tall;
	float beat = floor(t * 12.0);
	float bend = sin(t * 5.2 + id * 2.1 - y * 3.4) * 0.16 + sin(t * 8.3 + id * 4.0 - y * 5.0) * 0.06;
	float x = p.x - at - bend * y * y * 1.7 - at * y * 0.25;
	float w = fat * pow(max(1.0 - y, 0.0), 0.85) * (0.62 + 1.25 * y * (1.0 - y) * 2.0) * step(-0.05, p.y);
	// Above its own tip a tongue is simply further and further away.
	return w - abs(x) - max(y - 1.0, 0.0) * 0.9 + (value_noise(vec2(x * 9.0 + id * 5.0, p.y * 6.0 - beat * 0.37)) - 0.5) * 0.05 * step(y, 1.0);
}

float body(vec2 p, float t, float shrink) {
	float f = tongue(p, 0.0, 0.94 + 0.05 * sin(t * 6.1), 0.40 * shrink, t, 1.0 + seed);
	f = max(f, tongue(p, -0.30, 0.60 + 0.10 * sin(t * 7.3 + 1.0), 0.27 * shrink, t, 2.0 + seed));
	f = max(f, tongue(p, 0.31, 0.68 + 0.10 * sin(t * 5.7 + 2.0), 0.27 * shrink, t, 3.0 + seed));
	f = max(f, tongue(p, 0.13, 0.80 + 0.08 * sin(t * 8.7 + 4.0), 0.22 * shrink, t, 4.0 + seed));
	return f;
}

void fragment() {
	float t = DRAWING / 12.0 + seed;
	vec2 p = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y);
	float outer = body(p, t, 1.0);
	float w = max(fwidth(outer), 0.004);
	float a = smoothstep(-w, w, outer);
	// Scraps that have broken off the top.
	vec2 s = vec2(p.x * 3.4 + seed, p.y * 3.0 - t * 1.7);
	float scrap = value_noise(s * vec2(1.6, 1.0)) - 0.80 - abs(p.x) * 0.18;
	float sw = max(fwidth(scrap), 0.004);
	a = max(a, smoothstep(-sw, sw, scrap) * smoothstep(0.45, 0.6, p.y) * smoothstep(1.0, 0.85, p.y));
	vec3 col = mix(rim, skin, smoothstep(0.035, 0.035 + w * 2.0, max(outer, scrap)));
	float inner = body(vec2(p.x * 1.12, p.y * 1.28 + 0.03), t + 0.08, 0.72);
	col = mix(col, flesh, smoothstep(-w, w, inner));
	float core = body(vec2(p.x * 1.35, p.y * 1.85 + 0.05), t + 0.16, 0.55);
	col = mix(col, heart, smoothstep(-w, w, core));
	ALBEDO = col;
	ALPHA = a * smoothstep(0.0, 0.03, p.y);
}
