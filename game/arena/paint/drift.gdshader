shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
// Small things in the air, all on cards that face the camera. INSTANCE_CUSTOM:
// phase, size, kind, spare. `mode` picks what every card in the mesh is.

#include "shade.gdshaderinc"
#include "opening.gdshaderinc"

const int SMOKE = 0;
const int DUST = 1;
const int BIRDS = 2;
const int EMBERS = 3;

uniform int mode = 0;
uniform vec3 tone_a : source_color = vec3(0.90, 0.86, 0.78);
uniform vec3 tone_b : source_color = vec3(0.77, 0.72, 0.67);
// How much of what is behind it a puff of smoke hides.
uniform float thick = 0.8;
uniform sampler2D brush : repeat_enable, filter_linear_mipmap;

varying vec4 who;
varying float age;

void vertex() {
	who = INSTANCE_CUSTOM;
	float t = DRAWING / 12.0;
	vec3 centre = MODEL_MATRIX[3].xyz;
	float size = who.y;
	if (mode == SMOKE) {
		age = fract(t * 0.16 + who.x);
		centre += vec3(age * 1.9 + sin(age * 5.0 + who.x * 9.0) * 0.3, age * 5.2, age * -0.7) * size;
		size *= mix(0.35, 1.5, sqrt(age));
	} else if (mode == DUST) {
		age = fract(t * 0.03 + who.x);
		centre += vec3(sin(t * 0.21 + who.x * 50.0) * 1.6, sin(t * 0.17 + who.x * 31.0) * 0.8, cos(t * 0.19 + who.x * 17.0) * 1.6);
	} else if (mode == BIRDS) {
		float a = t * 0.06 * (0.7 + who.z) + who.x * TAU;
		centre += vec3(cos(a) * (16.0 + who.z * 14.0), sin(t * 0.3 + who.x * 9.0) * 2.0, sin(a) * (16.0 + who.z * 14.0));
	} else {
		age = fract(t * 0.42 + who.x);
		centre += vec3(sin(t * 1.7 + who.x * 40.0) * 0.28 * age, age * 2.4, cos(t * 1.3 + who.x * 23.0) * 0.28 * age);
		size *= 1.0 - age;
	}
	if (mode == DUST) {
		// A mote drifting past the lens would fill the picture: thin it out.
		size *= smoothstep(1.5, 5.0, distance(centre, CAMERA_POSITION_WORLD));
	}
	size *= step(opening_round(MODEL_MATRIX[3].xyz, CAMERA_POSITION_WORLD), -0.4);
	vec3 right = INV_VIEW_MATRIX[0].xyz;
	vec3 up = mode == BIRDS || mode == SMOKE ? vec3(0.0, 1.0, 0.0) : INV_VIEW_MATRIX[1].xyz;
	vec3 at = centre + (right * VERTEX.x + up * VERTEX.y) * size;
	VERTEX = at;
	MODELVIEW_MATRIX = VIEW_MATRIX;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float d = length(p);
	if (mode == SMOKE) {
		// Read round a circle, not along the angle, which has a seam where it ends.
		vec2 round_it = p / max(d, 0.001) * 1.6;
		float edge = value_noise(round_it + vec2(who.x * 30.0, age * 6.0 + who.x * 10.0)) * 0.34;
		float a = 1.0 - smoothstep(0.66 - edge, 0.72 - edge, d);
		float lit = smoothstep(-0.05, 0.05, p.x * -0.6 - p.y * 0.7 + (texture(brush, UV * 0.6 + who.x).r - 0.5) * 0.7);
		ALBEDO = mix(tone_b, tone_a, lit);
		ALPHA = a * thick * smoothstep(0.0, 0.08, age) * (1.0 - smoothstep(0.5, 1.0, age));
	} else if (mode == DUST) {
		ALBEDO = tone_a;
		ALPHA = (1.0 - smoothstep(0.6, 1.0, d)) * 0.55 * sin(age * PI);
	} else if (mode == BIRDS) {
		float beat = abs(sin(DRAWING * 0.55 + who.x * 20.0)) * step(0.3, sin(TIME * 0.4 + who.x * 15.0) + 0.6);
		float wing = p.y + abs(p.x) * mix(0.15, 0.75, beat) - 0.1;
		ALPHA = (1.0 - smoothstep(0.05, 0.11, abs(wing) + abs(p.x) * 0.06)) * step(abs(p.x), 0.95);
		ALBEDO = tone_b;
	} else {
		ALBEDO = mix(tone_b, tone_a, step(d, 0.55));
		ALPHA = 1.0 - smoothstep(0.80, 0.95, d);
	}
}
