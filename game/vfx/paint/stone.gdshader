shader_type spatial;
render_mode unshaded;
// Painted stone. Each face is one flat tone picked by which way it looks,
// with a worn, lighter border on the edges that face the light, a darker one
// on those that do not, a drawn line where faces meet, and dry brushwork over
// all of it. A band of colour can run through the stone; it is thrown a
// little out of line on every face, so it looks cut and not printed.
//
// It is lit by the same light as the fighters, from up and beside the eye,
// so stone and fighter belong to one drawing. See facets.gd for the mesh.

uniform vec3 base_color : source_color = vec3(0.55, 0.51, 0.45);
uniform vec3 light_color : source_color = vec3(0.72, 0.68, 0.60);
uniform vec3 shade_color : source_color = vec3(0.40, 0.36, 0.36);
uniform vec3 deep_color : source_color = vec3(0.28, 0.25, 0.28);
uniform vec3 band_color : source_color = vec3(0.18, 0.64, 0.42);
uniform vec3 band_light : source_color = vec3(0.40, 0.76, 0.56);
uniform vec3 band_shade : source_color = vec3(0.12, 0.30, 0.23);
uniform vec3 ink_color : source_color = vec3(0.16, 0.12, 0.12);
uniform vec3 band_axis = vec3(0.3, 0.9, 0.2);
uniform float band_at = 0.0;
// Half the width of the band in metres. 0 for none.
uniform float band_half = 0.0;
// A second, thinner band this far from the first. 0 for none.
uniform float band_gap = 0.0;
// Rough size of the stone in metres, so brushwork suits a pebble and a pillar.
uniform float size = 0.6;
uniform vec3 flash_color : source_color = vec3(1.0);
uniform float flash = 0.0;

varying vec3 p;
varying vec3 key;
varying vec3 way;

float hash(vec3 q) {
	q = fract(q * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yxz + 33.33);
	return fract((q.x + q.y) * q.z);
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
	p = VERTEX;
	key = normalize(vec3(0.55, 0.0, 0.5) + (VIEW_MATRIX * vec4(0.0, 0.80, 0.0, 0.0)).xyz);
	way = mat3(MODELVIEW_MATRIX) * TANGENT;
}

void fragment() {
	float s = 1.0 / max(size, 0.03);
	float dry = noise(p * s * vec3(7.0, 2.6, 7.0) + 3.0) * 0.6 + noise(p * s * vec3(19.0, 7.0, 19.0)) * 0.4;
	float blotch = noise(p * s * 2.3 + 11.0);
	float facing = dot(NORMAL, key) + (COLOR.g - 0.5) * 0.46 + (blotch - 0.5) * 0.14;
	float to_light = smoothstep(0.60, 0.64, facing);
	float to_shade = 1.0 - smoothstep(0.24, 0.28, facing);
	float to_deep = 1.0 - smoothstep(-0.14, -0.10, facing);
	vec3 col = mix(mix(mix(base_color, light_color, to_light), shade_color, to_shade), deep_color, to_deep);
	float line = 0.0;
	if (band_half > 0.0) {
		float at = dot(p, normalize(band_axis)) - band_at + (COLOR.b - 0.5) * band_half * 0.9;
		float d = abs(at) - band_half;
		if (band_gap > 0.0) {
			d = min(d, abs(at - band_gap) - band_half * 0.28);
		}
		vec3 band = mix(mix(band_color, band_light, to_light), band_shade, max(to_shade, to_deep));
		band *= 1.0 - to_deep * 0.25;
		col = mix(col, band, step(d, 0.0));
		line = (1.0 - smoothstep(size * 0.007, size * 0.014, abs(d))) * 0.85;
	}
	// The worn border: light where the edge looks at the light.
	if (COLOR.r > 0.001) {
		float catch_ = dot(normalize(way + vec3(0.0001)), key);
		float worn = smoothstep(0.02, 0.45, catch_) * smoothstep(0.02, 0.5, COLOR.r) * smoothstep(0.22, 0.46, dry + 0.12);
		col = mix(col, mix(col * 1.30 + 0.04, light_color * 1.10, 0.35), worn * 0.80);
		col = mix(col, col * 0.80, smoothstep(0.15, 0.6, -catch_) * COLOR.r * 0.7);
	}
	// Dry brush over everything, and a few pits.
	col *= 1.0 + (dry - 0.5) * 0.17 + (blotch - 0.5) * 0.10;
	float pit = noise(p * s * 34.0 + 5.0);
	col = mix(col, col * 0.72, smoothstep(0.80, 0.86, pit) * 0.55);
	col = mix(col, ink_color, max(line, step(0.5, COLOR.a)));
	ALBEDO = mix(col, flash_color, flash);
}
