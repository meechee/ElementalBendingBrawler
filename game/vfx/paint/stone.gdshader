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
// 0 is sound stone. Up to 1, cracks open across the faces and through them.
instance uniform float cracked = 0.0;
uniform vec3 flash_color : source_color = vec3(1.0);
uniform float flash = 0.0;

varying vec3 p;
varying vec3 key;
varying vec3 way;
varying vec3 out_way;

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

// Distance to the wall between the two nearest of a scatter of points: 0 on
// the wall. The walls cut a solid into lumps, the way it would come apart.
float wall(vec3 q) {
	vec3 i = floor(q);
	vec3 f = q - i;
	float a = 9.0;
	float b = 9.0;
	for (int x = -1; x <= 1; x++) {
		for (int y = -1; y <= 1; y++) {
			for (int z = -1; z <= 1; z++) {
				vec3 g = vec3(float(x), float(y), float(z));
				vec3 c = i + g;
				float d = length(g + vec3(hash(c), hash(c + 17.3), hash(c + 41.7)) - f);
				b = min(b, max(a, d));
				a = min(a, d);
			}
		}
	}
	return b - a;
}

void vertex() {
	p = VERTEX;
	key = normalize(vec3(0.55, 0.0, 0.5) + (VIEW_MATRIX * vec4(0.0, 0.80, 0.0, 0.0)).xyz);
	way = mat3(MODELVIEW_MATRIX) * TANGENT;
	out_way = mat3(MODELVIEW_MATRIX) * VERTEX;
}

void fragment() {
	float s = 1.0 / max(size, 0.03);
	float dry = noise(p * s * vec3(7.0, 2.6, 7.0) + 3.0) * 0.6 + noise(p * s * vec3(19.0, 7.0, 19.0)) * 0.4;
	float blotch = noise(p * s * 2.3 + 11.0);
	// A face is mostly one tone, but the whole stone also turns from light to
	// dark like the lump it is, and the brush leaves patches with hard, dry
	// edges where one tone was laid over another.
	float facing = dot(NORMAL, key) * 0.80 + dot(normalize(out_way + vec3(0.0001)), key) * 0.30
		+ (COLOR.g - 0.5) * 0.36 + (blotch - 0.5) * 0.24 + (dry - 0.5) * 0.12;
	// As crisp close up as far off.
	float soft = clamp(fwidth(facing), 0.0004, 0.05);
	float to_light = smoothstep(0.66 - soft, 0.66 + soft, facing);
	float to_glow = smoothstep(0.435 - soft, 0.435 + soft, facing);
	float to_shade = 1.0 - smoothstep(0.22 - soft, 0.22 + soft, facing);
	float to_dusk = 1.0 - smoothstep(0.025 - soft, 0.025 + soft, facing);
	float to_deep = 1.0 - smoothstep(-0.20 - soft, -0.20 + soft, facing);
	vec3 col = mix(base_color, mix(base_color, light_color, 0.42), to_glow);
	col = mix(col, light_color, to_light);
	col = mix(col, shade_color, to_shade);
	col = mix(col, mix(shade_color, deep_color, 0.50), to_dusk);
	col = mix(col, deep_color, to_deep);
	float line = 0.0;
	if (band_half > 0.0) {
		float at = dot(p, normalize(band_axis)) - band_at + (COLOR.b - 0.5) * band_half * 0.9;
		float d = abs(at) - band_half;
		if (band_gap > 0.0) {
			d = min(d, abs(at - band_gap) - band_half * 0.28);
		}
		vec3 band = mix(band_color, mix(band_color, band_light, 0.45), to_glow);
		band = mix(band, band_light, to_light);
		band = mix(band, mix(band_color, band_shade, 0.62), to_shade);
		band = mix(band, band_shade, to_dusk);
		band *= 1.0 - to_deep * 0.25;
		col = mix(col, band, step(d, 0.0));
		float hair = clamp(fwidth(d), 0.0002, 0.02);
		line = (1.0 - smoothstep(size * 0.008 - hair, size * 0.008 + hair, abs(d))) * 0.85;
	}
	// The worn border: light where the edge looks at the light.
	if (COLOR.r > 0.001) {
		float catch_ = dot(normalize(way + vec3(0.0001)), key);
		// Never the same width twice: chewed away here, gone altogether there.
		float chew = noise(p * s * 5.5 + 2.0) * 0.75 + dry * 0.45;
		float worn = smoothstep(0.02, 0.35, catch_) * smoothstep(chew - 0.03, chew + 0.03, COLOR.r);
		col = mix(col, mix(col * 1.28 + 0.035, light_color * 1.12, 0.40), worn * 0.85);
		col = mix(col, col * 0.80, smoothstep(0.15, 0.6, -catch_) * smoothstep(chew - 0.03, chew + 0.03, COLOR.r) * 0.7);
	}
	// Dry brush over everything, and a few pits.
	col *= 1.0 + (dry - 0.5) * 0.16 + (noise(p * s * 1.2 + 31.0) - 0.5) * 0.10;
	float pit = noise(p * s * 34.0 + 5.0);
	col = mix(col, col * 0.72, smoothstep(0.80, 0.86, pit) * 0.55);
	if (cracked > 0.0) {
		vec3 bent = p * s * 1.35 + (vec3(noise(p * s * 4.0), noise(p * s * 4.0 + 7.0), noise(p * s * 4.0 + 19.0)) - 0.5) * 0.5;
		float gap = cracked * (0.04 + 0.13 * noise(p * s * 2.2 + 21.0));
		float open = wall(bent);
		// Fresh stone shows pale along both lips of a crack.
		col = mix(col, mix(col * 1.22, light_color, 0.45), (1.0 - smoothstep(gap, gap + 0.09, open)) * 0.75);
		line = max(line, 1.0 - smoothstep(gap * 0.72, gap, open));
	}
	col = mix(col, ink_color, max(line, step(0.5, COLOR.a)));
	ALBEDO = mix(col, flash_color, flash);
}
