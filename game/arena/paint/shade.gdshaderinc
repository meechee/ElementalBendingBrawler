// The one place for how the arena sits in light. A surface is either in the
// sun or in shade with a hard edge between, as in a painted cel. The stone is
// warm, so shade is cool: that contrast is what makes the sun feel hot.
#define SHADE_TINT vec3(0.596, 0.620, 0.744)
// The same tint as light, for light(): what `source_color` would have done.
#define SHADE (SHADE_TINT * (SHADE_TINT * (SHADE_TINT * 0.305306 + 0.682171) + 0.012523))

// The air between the player and the far side: pale and warm, so what is far
// steps back behind the fight.
#define HAZE_COLOR vec3(0.965, 0.900, 0.745)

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
