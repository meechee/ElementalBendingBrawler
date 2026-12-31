shader_type spatial;
render_mode unshaded, cull_disabled, skip_vertex_transform, shadows_disabled, depth_draw_never;
// A puff of dust, drawn: one or two round heads with a row of small ones at
// their feet, on a wisp that runs out to a point on either side along the
// floor. Every head is one flat tone inside a thin line, with a scalloped
// shade on its low side. As it wears it settles: the heads draw in and sink
// into the wisp one after the other, and the wisp gets long and thin.
//
// It stands on the floor at the origin of its card and always turns to the
// eye. With `loose` it hangs in the air instead, round its origin: no wisp
// and no floor, and it draws in where it is. Lengths in here are in half
// heights of the card.

uniform vec3 main_color : source_color = vec3(0.86, 0.84, 0.74);
uniform vec3 light_color : source_color = vec3(0.95, 0.93, 0.84);
uniform vec3 dark_color : source_color = vec3(0.72, 0.71, 0.60);
// 0 fresh, 1 gone. Raised as the effect ages.
uniform float wear = 0.0;
uniform float seed = 0.0;
// Which way it is blown across the card, -1 to 1: the heads trail behind.
uniform float lean = 0.0;
uniform float thick = 0.97;
uniform float loose = 0.0;

const float FLOOR = -0.80;
const int HEADS = 3;
const int FEET = 6;
const int FLECKS = 3;

varying flat float aspect;

float hash(float n) {
	return fract(sin(n * 127.1 + 3.7) * 43758.5453);
}

float hash2(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash2(i), hash2(i + vec2(1.0, 0.0)), f.x), mix(hash2(i + vec2(0.0, 1.0)), hash2(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	vec3 at = (MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec3 up = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz + vec3(0.0, 0.35, 0.0));
	float wide = length(MODEL_MATRIX[0].xyz);
	float tall = length(MODEL_MATRIX[1].xyz);
	aspect = wide / max(tall, 0.0001);
	VERTEX = at + vec3(1.0, 0.0, 0.0) * VERTEX.x * wide + up * VERTEX.y * tall;
	NORMAL = vec3(0.0, 0.0, 1.0);
}

// Lay one round head over what is there already. `edge` keeps how far this
// point is inside of the whole, for the line round it.
void head(vec2 q, vec2 c, float r, float px, float pen, vec3 flat_tone, vec3 shade, vec3 ink, inout vec3 col, inout float cover, inout float edge) {
	if (r < 0.012) {
		return;
	}
	vec2 on = (q - c) / r;
	float e = (length(on) - 1.0) * r;
	float inside = clamp(0.5 - e / px, 0.0, 1.0);
	if (inside <= 0.0) {
		return;
	}
	// The shade is a row of smaller heads pressed into the low side.
	float low = min(length(on - vec2(0.66, -0.36)) - 0.42, min(length(on - vec2(0.16, -0.82)) - 0.52, length(on - vec2(-0.52, -0.90)) - 0.36));
	vec3 tone = mix(flat_tone, shade, clamp(0.5 - low * r / px, 0.0, 1.0));
	// Where it stands before another head the line is only drawn round the
	// crown, and gives out towards the foot.
	float rim = clamp(0.5 + (e + pen * 0.8) / px, 0.0, 1.0) * smoothstep(-0.25, 0.35, on.y + on.x * 0.25);
	tone = mix(tone, ink, rim * 0.62 * cover);
	col = mix(col, tone, inside);
	cover = max(cover, inside);
	edge = max(edge, -e);
}

void fragment() {
	vec2 q = vec2((UV.x * 2.0 - 1.0) * aspect, 1.0 - UV.y * 2.0);
	float px = max(fwidth(q.y), 0.0005);
	float pen = clamp(px * 1.4, 0.018, 0.05);
	// No compass was used.
	q += (vec2(noise(q * 2.7 + seed), noise(q * 2.7 + seed + 19.0)) - 0.5) * 0.045;
	vec3 flat_tone = mix(main_color, light_color, 0.55);
	vec3 ink = dark_color * vec3(0.62, 0.55, 0.48);
	vec3 col = flat_tone;
	float cover = 0.0;
	float edge = -1.0;
	float side = hash(seed + 0.3) < 0.5 ? -1.0 : 1.0;

	float reach = aspect * 0.97;
	float u = clamp((q.x + lean * 0.30) / reach, -1.0, 1.0);
	float base = FLOOR - 0.10 + 0.08 * u * u;

	// The big ones, the tallest at the back.
	for (int i = 0; i < HEADS; i++) {
		float k = seed + float(i) * 7.31;
		float r = (i == 0 ? 0.60 : (i == 1 ? 0.43 : 0.29)) * mix(0.82, 1.08, hash(k + 0.7));
		float x = i == 0 ? (hash(k + 1.9) - 0.5) * 0.40 : (i == 1 ? side : -side) * mix(0.55, 0.88, hash(k + 1.9));
		float y = r * mix(0.75, 1.10, hash(k + 3.1));
		x -= lean * y * 0.55;
		float gone = smoothstep(0.30 * hash(k + 5.3), 0.70 + 0.30 * hash(k + 6.7), wear);
		vec2 at = vec2(x * (1.0 + 0.30 * wear), FLOOR + y - gone * (y + r * 0.62));
		float left = 1.0 - 0.45 * gone;
		if (loose > 0.5) {
			at = vec2(x * 0.62, (hash(k + 8.1) - 0.5) * 0.5);
			left = 1.0 - gone;
		}
		head(q, at, r * left, px, pen, flat_tone, dark_color, ink, col, cover, edge);
	}
	// The wisp along the floor. What has sunk below it is gone.
	float body = 0.30 * (1.0 - u * u) * (1.0 - u * u) * (1.0 - smoothstep(0.35, 1.0, wear));
	float e = max(q.y - base - body, base - q.y);
	float wisp = clamp(0.5 - e / px, 0.0, 1.0) * step(0.012, body) * (1.0 - loose);
	vec3 wet = mix(flat_tone, dark_color, clamp(0.5 - (q.y - base - body * 0.40) / px, 0.0, 1.0));
	col = mix(col, wet, wisp);
	cover = max(cover, wisp);
	edge = max(edge, -e * wisp);
	// And the small ones that stand on it, in front of everything.
	for (int i = 0; i < FEET; i++) {
		float k = seed + 40.0 + float(i) * 5.03;
		float v = (float(i) + 0.5 + (hash(k) - 0.5) * 0.8) / float(FEET) * 2.0 - 1.0;
		float r = mix(0.12, 0.30, hash(k + 2.9)) * (1.0 - 0.60 * v * v);
		float y = r * mix(0.20, 0.70, hash(k + 4.7)) - 0.06;
		float gone = smoothstep(0.40 * hash(k + 6.1), 0.65 + 0.35 * hash(k + 8.3), wear);
		vec2 at = vec2(v * reach * (0.78 + 0.12 * wear) - lean * 0.12, FLOOR + y - gone * (y + r * 0.9));
		float left = 1.0 - 0.35 * gone;
		if (loose > 0.5) {
			float turn = (float(i) + hash(k)) / float(FEET) * 6.283;
			at = vec2(cos(turn) * 0.60, sin(turn) * 0.48);
			left = 1.0 - gone;
		}
		head(q, at, r * left, px, pen * 0.85, flat_tone, dark_color, ink, col, cover, edge);
	}
	cover *= max(loose, clamp(0.5 + (q.y - base) / px, 0.0, 1.0));
	// The line round the whole of it, thinner along the floor.
	col = mix(col, ink, clamp(0.5 + (pen - edge) / px, 0.0, 1.0) * 0.80 * max(loose, smoothstep(FLOOR - 0.12, FLOOR + 0.10, q.y)));

	// Loose flecks thrown up over it.
	for (int i = 0; i < FLECKS; i++) {
		float k = seed + float(i) * 3.17;
		vec2 c = vec2((hash(k) - 0.5) * aspect * 1.4, mix(-0.3, 0.50, hash(k + 1.1)) + wear * 0.40);
		float r = mix(0.028, 0.055, hash(k + 2.3)) * (1.0 - smoothstep(0.35, 0.8, wear)) * smoothstep(0.0, 0.05, wear);
		float d = length(q - c) - r;
		float in_ = clamp(0.5 - d / px, 0.0, 1.0) * step(0.012, r);
		col = mix(col, mix(ink, flat_tone, clamp(0.5 - (d + pen * 0.7) / px, 0.0, 1.0)), in_);
		cover = max(cover, in_);
	}
	ALBEDO = col;
	ALPHA = cover * thick;
}
