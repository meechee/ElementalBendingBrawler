shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
// A body of water as a brush would paint it: flat washes of mineral blue,
// pooled dark underneath and thin on top, inside an ink line that swells and
// thins like the one round the fighters. A few long ink lines run with the
// flow, a band of bare paper lies along the top, and the tail runs dry in
// hairs. Foam (COLOR.r) is drawn as curls with their own ink. Nothing in it
// is see-through.
//
// UV.x runs along the flow, head to tail, in metres; UV.y across it, 0..1.

#include "flow.gdshaderinc"

uniform vec3 main_color : source_color = vec3(0.08, 0.34, 0.78);
uniform vec3 light_color : source_color = vec3(0.48, 0.72, 0.86);
uniform vec3 foam_color : source_color = vec3(0.92, 0.96, 1.0);
uniform vec3 dark_color : source_color = vec3(0.04, 0.16, 0.42);
uniform vec3 ink_color : source_color = vec3(0.03, 0.06, 0.13);
// Metres a second the lines run back along it.
uniform float flow = 5.0;
// 0 whole, 1 gone. It draws out into threads and the threads into drops.
uniform float wear = 0.0;
uniform float seed = 0.0;
// How wide the ink round it is at its broadest, 0..1.
uniform float line = 0.20;
// How many lines there are across it.
uniform float lanes = 1.5;
// How far its sides wander, as a share of how thick it is.
uniform float wander = 0.34;
// How far the crests are cut in from the side, as a share of half its width.
uniform float crests = 0.42;
// 1 draws the foam as curls, 0 as one ragged white tip: curls on a small body
// seen end on wrap round it into a wheel.
uniform float curling = 1.0;
// How far it runs dry towards the tail, and how much lighter one side is than
// the other: what stands upright has no top to catch the light.
uniform float dries = 0.62;
uniform float sided = 0.20;

varying vec3 world_up;
varying vec3 runs;
varying float share;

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

// How far it is to the middle of the nearest curl of foam, and to its edge.
vec2 curls(vec2 p) {
	vec2 cell = floor(p);
	float best = 9.0;
	float next = 9.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 c = cell + vec2(float(x), float(y));
			vec2 at = c + 0.5 + (vec2(hash(c), hash(c + 17.3)) - 0.5) * 0.7;
			float d = distance(p, at);
			if (d < best) {
				next = best;
				best = d;
			} else if (d < next) {
				next = d;
			}
		}
	}
	return vec2(best, next - best);
}

void vertex() {
	share = UV.x;
	runs = path_count < 2 ? vec3(0.0) : (MODELVIEW_MATRIX * vec4(path_run(UV.x), 0.0)).xyz;
	if (path_count > 1) {
		float thick = path_at(UV.x * float(path_count - 1)).w * path_share;
		float along = UV.x * path_long + TIME * flow * 0.6;
		path_bend(VERTEX, NORMAL, UV, UV2, COLOR);
		// Both sides wander on their own, so it is never a pipe.
		float half_turn = cos(UV.y * TAU) * 0.8;
		float out_by = noise(vec2(along * 1.5, seed + half_turn)) + 0.5 * noise(vec2(along * 3.4, seed + 7.0 + half_turn)) - 0.75;
		VERTEX += NORMAL * thick * wander * 1.6 * out_by;
		// Never finer than the screen can draw, or a thin end turns to dots.
		float pixel = -(MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).z * 2.0 / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
		VERTEX += NORMAL * max(pixel * 1.3 - thick * (1.0 + wander * 1.6 * out_by), 0.0);
	}
	world_up = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
}

void fragment() {
	vec3 n = normalize(NORMAL);
	float up = normalize(world_up).y;
	if (!FRONT_FACING) {
		n = -n;
		up = -up;
	}
	float face = abs(dot(n, VIEW));
	// It runs on every frame, as smooth as the fighters.
	float now = TIME;
	// Where it is across the body: as the eye sees it on a round one, by the
	// mesh on a sheet, whose UV.x runs only from 0 to 1.
	bool sheet = path_count < 2;
	float along = UV.x * (sheet ? 2.5 : 1.0) + now * flow;
	float side = (UV.y * 2.0 - 1.0) * 2.4;
	if (dot(runs, runs) > 0.0) {
		vec3 across = cross(runs, VIEW);
		side = dot(across, across) > 0.0001 ? dot(n, normalize(across)) : 0.0;
	}
	float bend = noise(vec2(along * 0.55, seed)) - 0.5;
	float lane = side * lanes * (sheet ? 1.7 : 1.0) + bend * 1.5 + seed;
	float hair = noise(vec2(along * 0.30, side * 9.0 + seed * 5.0)) * 0.6 + noise(vec2(along * 0.9 + 5.0, side * 17.0 + seed)) * 0.4;
	// Hairs too fine to draw are left out, and the stroke stays whole there.
	hair = mix(hair, 0.66, smoothstep(0.25, 0.7, fwidth(side * 9.0)));
	// Dry towards the tail: the brush lets the ground through in hairs.
	float dry = sheet ? 0.0 : smoothstep(0.58, 1.02, share) * dries;
	// Breaking up, it goes to threads first, then the threads to drops.
	float drops = noise(vec2(UV.x * 0.9 - now * 1.2, lane * 0.7 + seed * 3.0));
	// Right before the eye it comes apart too, or it is a blue wall.
	float worn = max(wear, 1.0 - smoothstep(0.7, 1.7, length(VERTEX)));
	// How far in from its side, 0 at the side and 1 in the middle.
	float deep = sheet ? 1.0 - abs(UV.y * 2.0 - 1.0) : 1.0 - sqrt(max(1.0 - face * face, 0.0));
	// Crests: here and there the upper side breaks into hooks that lean back
	// along the flow, each cut out of the body and white at its lip.
	float turn = (along * 1.25 + deep * 0.9) + noise(vec2(along * 0.8, seed + 11.0)) * 0.9 + seed;
	float hook = fract(turn);
	hook = pow(hook, 1.7) * (1.0 - smoothstep(0.86, 1.0, hook));
	float breaks = smoothstep(0.50, 0.70, noise(vec2(along * 0.26, seed + 5.0 + step(0.0, side) * 9.0)) + up * 0.16);
	float bite = sheet ? 0.0 : crests * breaks * hook * (0.6 + 0.6 * hash(vec2(floor(turn), seed)));
	float gone = max(worn * 1.12 - (hair * 0.62 + drops * 0.38), max(dry - hair, bite - deep));
	// It opens in hairs before a fighter it must not hide.
	gone = max(gone, before_them(VERTEX, VIEW_MATRIX) * 1.3 - hair);
	if (gone > 0.0) {
		discard;
	}
	// Three washes laid side by side, with the uneven edge a brush leaves.
	float rough = (hair - 0.5) * 0.34 + bend * 0.5;
	// A sheet is thin at its crest and pools at its foot.
	float tone = (sheet ? up * 0.42 + 0.42 - 0.34 * UV.x : up * 0.48 - side * sided) + rough;
	vec3 col = mix(dark_color, main_color, smoothstep(-0.30, -0.26, tone));
	col = mix(col, light_color, smoothstep(0.30, 0.34, tone));
	// The pigment settles unevenly.
	col *= 0.93 + 0.14 * noise(vec2(along * 2.2, side * 3.0 + seed));
	// Bare paper along the top, wide here and gone there.
	float paper = 0.80 - 0.26 * noise(vec2(along * 0.42 + 3.0, seed + 2.0));
	col = mix(col, foam_color, smoothstep(paper, paper + 0.03, tone + hair * 0.16));
	// Ink lines that run with it: each is pressed on, swells and lifts off.
	float which = floor(lane);
	float press = noise(vec2(along * 0.60 + which * 7.0, which * 3.1 + seed)) - (sheet ? 0.26 : 0.36);
	float off = abs(fract(lane) - 0.5);
	float pen = max(fwidth(lane), 0.0005);
	float drawn = 1.0 - smoothstep(-pen, pen, off - press * 0.17);
	col = mix(col, tone > 0.30 ? main_color : ink_color, drawn * step(0.0, press) * 0.92);
	// Foam: curls that crowd towards the tip, white with an inked rim.
	float full = COLOR.r;
	if (full > 0.02 || worn > 0.05) {
		vec2 at = vec2(along * 0.55 + UV.x * 3.0, sheet ? side * 2.6 : side * 1.35 + 9.0) + seed;
		vec2 curl = curls(at * vec2(1.35, 1.0));
		// The middle of a curl counts for no more than its rim, or one alone
		// ahead of the rest is a ringed dot, and a wave with a dot has an eye.
		float crowd = full * 1.5 - mix(0.25 + 0.55 * hair, max(curl.x, 0.36), curling) * 0.60 - 0.26;
		float fine = max(fwidth(crowd), 0.002);
		float white = smoothstep(-fine, fine, crowd);
		col = mix(col, foam_color, white);
		// A comma of pale blue inside each and ink round the whole.
		float inside = smoothstep(0.30, 0.34, curl.x) * smoothstep(0.02, 0.05, curl.y) * step(0.0, sin(curl.x * 9.0 + at.y * 4.0));
		col = mix(col, light_color, white * inside * 0.85 * curling);
		float ring = 1.0 - smoothstep(0.045, 0.045 + fine, abs(crowd - 0.02));
		col = mix(col, ink_color, ring * step(0.05, full));
	}
	// The white lip of a crest, with a thin line where it meets the blue.
	float lip = (0.08 + 0.24 * hook) * breaks * step(0.001, crests) * (sheet ? 0.0 : 1.0);
	float in_from = deep - bite;
	float nib = max(fwidth(in_from), 0.004);
	col = mix(col, foam_color, (1.0 - smoothstep(lip - nib, lip + nib, in_from)) * step(0.02, lip));
	col = mix(col, dark_color, (1.0 - smoothstep(0.018, 0.018 + nib, abs(in_from - lip))) * step(0.12, lip));
	// The ink round it, heavy underneath and light on top, never even.
	float weight = line * (0.18 + 0.62 * noise(vec2(along * 0.75, seed + sign(side) * 4.0))) * (1.0 - 0.45 * up);
	float ink = 1.0 - smoothstep(weight - nib, weight + nib, in_from);
	// A body seen end on is nearly all edge. The brush is only so wide, so
	// the ink is held to a width in metres as well.
	float pixel = -VERTEX.z * 2.0 / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
	float reach = in_from / max(length(vec2(dFdx(in_from), dFdy(in_from))), 0.0001) * pixel;
	float widest = max(weight * 0.36, pixel * 1.5);
	ink *= 1.0 - smoothstep(widest - pixel, widest + pixel, reach);
	col = mix(col, ink_color, ink);
	ALBEDO = col;
}
