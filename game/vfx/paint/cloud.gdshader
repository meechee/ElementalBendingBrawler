shader_type spatial;
render_mode unshaded, cull_disabled, skip_vertex_transform, shadows_disabled, depth_draw_never;
// A billow of dust, painted: round lobes with a crisp, lit crown and a body
// that thins out towards the floor. It stands on the bottom of its card and
// always turns to the eye. As it wears it shrinks lobe by lobe and is eaten
// into from behind.

uniform vec3 main_color : source_color = vec3(0.86, 0.84, 0.74);
uniform vec3 light_color : source_color = vec3(0.95, 0.93, 0.84);
uniform vec3 dark_color : source_color = vec3(0.72, 0.71, 0.60);
uniform float wear = 0.0;
uniform float seed = 0.0;
// Which way it is blown across the card, -1 to 1: the lobes trail off.
uniform float lean = 0.0;
uniform float thick = 0.84;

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

void vertex() {
	vec3 at = (MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec3 up = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz + vec3(0.0, 0.35, 0.0));
	float wide = length(MODEL_MATRIX[0].xyz);
	float tall = length(MODEL_MATRIX[1].xyz);
	VERTEX = at + vec3(1.0, 0.0, 0.0) * VERTEX.x * wide + up * VERTEX.y * tall;
	NORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	vec2 p = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y * 2.0);
	vec2 q = p + (vec2(noise(p * 3.2 + seed), noise(p * 3.2 + seed + 19.0)) - 0.5) * 0.13;
	float d = 10.0;
	vec2 on = vec2(0.0);
	for (int i = 0; i < 5; i++) {
		float k = float(i) + seed * 1.37;
		float x = (mod(float(i) * 0.382 + hash(vec2(k, 1.7)) * 0.25, 1.0) - 0.5) * 1.30;
		float far = abs(x) / 0.65;
		float y = mix(-0.62, 0.30, hash(vec2(k, 4.1)) * (1.0 - far * far * 0.7));
		// Old dust settles: what is left of it lies low and never hangs in the
		// air as loose spots.
		y -= (y + 0.62) * wear * 0.55;
		x += lean * (y + 0.6) * 0.5;
		float r = mix(0.27, 0.47, hash(vec2(k, 7.3))) * (1.0 - far * 0.40);
		r *= 1.0 - smoothstep(hash(vec2(k, 9.9)) * 0.6, 1.0, wear) * 0.95;
		if (r < 0.13) {
			continue;
		}
		vec2 off = q - vec2(x, y);
		float e = length(off * vec2(0.92, 1.0)) - r;
		if (e < d) {
			d = e;
			on = off / max(r, 0.02);
		}
	}
	float bristle = noise(vec2(p.x * 9.0 + p.y * 5.0, p.y * 16.0 - p.x * 4.0) + seed * 3.0);
	// The sides are dabbed on: a clean outline would make a stone of it.
	float bite = (bristle - 0.5) * 0.15;
	float cover = 1.0 - smoothstep(-0.018, 0.0, d + bite);
	cover *= smoothstep(-0.98, -0.30, p.y + (bristle - 0.5) * 0.35);
	cover *= 1.0 - smoothstep(0.55, 1.0, wear + (bristle - 0.5) * 0.4);
	float lit = dot(on, normalize(vec2(0.45, 0.85))) + (bristle - 0.5) * 0.15;
	vec3 col = mix(main_color, light_color, smoothstep(0.40, 0.48, lit));
	col = mix(col, dark_color, (1.0 - smoothstep(-0.38, -0.22, lit)) * 0.45);
	// A thin drawn edge, only where one lobe stands in front of the next.
	col = mix(col, dark_color, smoothstep(-0.044, -0.026, d + bite) * smoothstep(-0.35, 0.1, p.y) * 0.30);
	ALBEDO = col;
	// Thickest at the crown, and the floor shows through what is under it.
	ALPHA = cover * thick * mix(0.55, 1.0, smoothstep(-0.55, 0.15, lit)) * (1.0 - 0.35 * wear);
}
