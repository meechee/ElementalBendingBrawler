shader_type spatial;
render_mode ambient_light_disabled, specular_disabled;
// A puff of steam, painted: a bright crown over a cool belly, with a ragged
// brush edge between the two and a few curling strokes. It is lit from above
// whatever the sun does, so a pile of puffs reads as one soft mass instead of
// a heap of balls each cut in half by the same light.

uniform vec3 light_color : source_color = vec3(0.945, 0.98, 0.973);
uniform vec3 mid_color : source_color = vec3(0.82, 0.88, 0.93);
uniform vec3 deep_color : source_color = vec3(0.66, 0.74, 0.84);
uniform float drawing = 0.0;

varying vec3 dir;
varying float high;
varying float pick;

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
		mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	pick = float(INSTANCE_ID % 7) * 3.7;
	dir = normalize(VERTEX);
	// Swell the ball unevenly, so its outline is not a circle.
	float swell = 0.5 * sin(dir.x * 3.1 + pick) * cos(dir.z * 2.7 - pick) + 0.35 * sin(dir.y * 4.0 + pick * 1.7);
	VERTEX *= 1.0 + 0.13 * swell;
	high = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
}

float cut(float edge, float x) {
	float w = max(fwidth(x), 0.0001);
	return smoothstep(edge - w, edge + w, x);
}

void fragment() {
	vec2 round_it = vec2(dir.x + dir.z * 0.6, dir.y + dir.z * 0.35) * 2.4 + pick;
	float brush = (noise(round_it * 2.2 + floor(drawing / 3.0) * 0.12) - 0.5) * 0.42
		+ (noise(round_it * vec2(3.0, 9.0)) - 0.5) * 0.12;
	float lift = dir.y + brush;
	vec3 col = mix(mid_color, light_color, cut(0.12, lift));
	col = mix(deep_color, col, cut(-0.42, lift));
	// The foot of the cloud sits in its own shade.
	col = mix(deep_color, col, cut(0.28, high + brush * 0.5));
	ALBEDO = col;
}

void light() {
	// Only the arena's own flat shade, and faintly: steam holds light.
	if (LIGHT_IS_DIRECTIONAL) {
		DIFFUSE_LIGHT += vec3(1.0);
	}
}
