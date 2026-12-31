// The one place for how the arena sits in light. A surface is either in the
// sun or in shade with a hard edge between, as in a painted cel. The sand is
// warm and so is its shade: umber, a little towards plum.
#define SHADE_TINT vec3(0.660, 0.600, 0.620)
// The same tint as light, for light(): what `source_color` would have done.
#define SHADE (SHADE_TINT * (SHADE_TINT * (SHADE_TINT * 0.305306 + 0.682171) + 0.012523))

// The air between the player and the far side takes the sky's blue, so what is
// far steps back behind the fight.
#define HAZE_COLOR vec3(0.690, 0.830, 0.930)

// Drawings are held for a twelfth of a second. Anything that moves in the
// arena moves on this clock, like the fighters.
#define DRAWING floor(TIME * 12.0)

float hash1(float n) {
	return fract(sin(n * 127.1) * 43758.5453);
}

float hash2(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash2(i), hash2(i + vec2(1.0, 0.0)), f.x),
		mix(hash2(i + vec2(0.0, 1.0)), hash2(i + vec2(1.0, 1.0)), f.x), f.y);
}

// 1 in the sun, 0 in shade.
float sun_edge(float attenuation, float facing, float graze) {
	return smoothstep(0.42, 0.58, attenuation) * smoothstep(graze - 0.012, graze + 0.012, facing);
}

// Two clean bands of warm light round a flame.
float flame_bands(float attenuation) {
	return smoothstep(0.02, 0.06, attenuation) + smoothstep(0.2, 0.26, attenuation);
}

// The same light laid on wet: one soft pool with a brighter heart.
float flame_pool(float attenuation) {
	return smoothstep(0.0, 0.55, attenuation) * 1.5 + smoothstep(0.30, 0.9, attenuation) * 0.7;
}

// How far into a painted shape a spot is, as a clean edge at any size. The
// shape is stored as a distance: 0.5 is its edge.
float cut(float d, float at) {
	float w = max(fwidth(d) * 0.75, 0.004);
	return smoothstep(at - w, at + w, d);
}

// Our mark: three stones balanced one on another, and a chip fallen either
// side. `q` runs from -1 to 1 across it, y up. Above 0 is inside.
float egg(vec2 q, vec2 at, vec2 size, float lean) {
	vec2 d = mat2(vec2(cos(lean), -sin(lean)), vec2(sin(lean), cos(lean))) * (q - at) / size;
	return (1.0 - pow(pow(abs(d.x), 2.5) + pow(abs(d.y), 2.5), 0.4)) * min(size.x, size.y);
}

float stones_mark(vec2 q) {
	float m = egg(q, vec2(0.02, -0.62), vec2(0.72, 0.29), 0.05);
	m = max(m, egg(q, vec2(-0.06, -0.02), vec2(0.50, 0.25), -0.13));
	m = max(m, egg(q, vec2(0.05, 0.56), vec2(0.27, 0.29), 0.20));
	m = max(m, egg(q, vec2(-0.70, 0.02), vec2(0.13, 0.10), 0.6));
	return max(m, egg(q, vec2(0.66, 0.22), vec2(0.10, 0.13), 0.4));
}
