shader_type sky;
// A late afternoon sky painted in gouache: gold at the horizon, paling upwards,
// and a few heaped clouds in three flat tones. Nothing moves; a backdrop
// that drifts pulls the eye off the fight.

uniform vec3 top_color : source_color = vec3(0.812, 0.878, 0.871);
uniform vec3 mid_color : source_color = vec3(0.953, 0.902, 0.753);
uniform vec3 horizon_color : source_color = vec3(0.984, 0.914, 0.722);
uniform vec3 cloud_light : source_color = vec3(1.000, 0.965, 0.847);
uniform vec3 cloud_mid : source_color = vec3(0.984, 0.910, 0.741);
uniform vec3 cloud_shade : source_color = vec3(0.933, 0.827, 0.643);
uniform vec3 ground_color : source_color = vec3(0.847, 0.741, 0.565);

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

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 5; i++) {
		v += a * noise(p);
		p = p * 2.03 + vec2(17.1, 9.2);
		a *= 0.5;
	}
	return v;
}

void sky() {
	vec3 d = normalize(EYEDIR);
	float h = clamp(d.y, -1.0, 1.0);
	vec3 col = mix(horizon_color, mid_color, smoothstep(0.0, 0.28, h));
	col = mix(col, top_color, smoothstep(0.2, 0.75, h));
	// Brushed bands in the blue.
	float band = fbm(vec2(atan(d.z, d.x) * 2.0, h * 9.0));
	col = mix(col, mid_color, smoothstep(0.55, 0.75, band) * 0.25 * smoothstep(0.1, 0.5, h));
	// Clouds: heaps with flat bottoms, sitting in a belt above the horizon.
	vec2 c = vec2(atan(d.z, d.x) * 1.6, h * 5.5);
	float heap = fbm(c * vec2(1.0, 1.6) + 3.0) + 0.25 * fbm(c * 3.1);
	float belt = smoothstep(0.06, 0.2, h) * (1.0 - smoothstep(0.42, 0.62, h));
	float body = smoothstep(0.66, 0.70, heap * belt + 0.22 * belt);
	float shade = smoothstep(0.66, 0.70, fbm((c + vec2(0.05, 0.14)) * vec2(1.0, 1.6) + 3.0) * belt + 0.22 * belt + 0.25 * fbm((c + vec2(0.05, 0.14)) * 3.1) * belt);
	float core = smoothstep(0.76, 0.80, heap * belt + 0.22 * belt);
	vec3 cloud = mix(cloud_shade, cloud_mid, shade);
	cloud = mix(cloud, cloud_light, core);
	col = mix(col, cloud, body * 0.92);
	if (h < 0.0) {
		col = mix(horizon_color, ground_color, smoothstep(0.0, -0.3, h));
	}
	COLOR = col;
}
