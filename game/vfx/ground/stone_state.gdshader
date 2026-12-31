shader_type spatial;
render_mode unshaded, depth_draw_never;
// Painted over a stone to show what has happened to it. Mud: wet earth has
// run down from the top. Glow: heat shows through in hot veins.

uniform bool hot = false;
uniform vec3 body_color : source_color = vec3(0.42, 0.35, 0.29);
uniform vec3 light_color : source_color = vec3(0.61, 0.75, 0.29);
uniform vec3 deep_color : source_color = vec3(0.27, 0.22, 0.2);
uniform float drawing = 0.0;
// Glow: 1 when it has just been lit, 0 when it is about to go cold.
uniform float strength = 1.0;
uniform float seed = 0.0;

varying vec3 p;
varying float up;

float hash(vec3 q) {
	q = fract(q * vec3(123.34, 456.21, 71.7));
	q += dot(q, q.yzx + 45.32);
	return fract(q.x * q.y * q.z);
}

float noise(vec3 q) {
	vec3 i = floor(q);
	vec3 f = fract(q);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y),
		f.z);
}

void vertex() {
	p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	up = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz).y;
}

float cut(float edge, float x) {
	float w = max(fwidth(x), 0.0001);
	return smoothstep(edge - w, edge + w, x);
}

void fragment() {
	if (hot) {
		// Veins where two noises cross, widest at the start.
		float beat = sin(floor(drawing) * 0.9) * 0.015;
		float vein = abs(noise(p * 2.6 + seed) - 0.5) + abs(noise(p * 5.0 + seed) - 0.5) * 0.35;
		float width = mix(0.03, 0.115, strength) + beat;
		float outer = 1.0 - cut(width, vein);
		float inner = 1.0 - cut(width * 0.45, vein);
		ALBEDO = mix(body_color, light_color, inner);
		ALPHA = max(outer, 0.30 * strength);
	} else {
		float run = noise(vec3(p.x * 3.4, p.y * 0.7, p.z * 3.4) + seed);
		float wet = cut(0.36, run + up * 0.25);
		float drip = cut(0.62, noise(vec3(p.x * 7.0, p.y * 1.1, p.z * 7.0) + seed + 9.0));
		ALBEDO = mix(mix(body_color, deep_color, cut(0.0, 0.25 - up)), light_color, drip * 0.0) * mix(1.0, 0.86, drip);
		ALPHA = wet * 0.94;
	}
}
