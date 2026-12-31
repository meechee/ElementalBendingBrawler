shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
// A solid body of water, drawn: deep blue that turns navy underneath and at
// its edge, long lines of lighter blue and white that run along it the way
// moving water is drawn, and foam only where the mesh says (COLOR.r) and
// where it is breaking up. Nothing in it is see-through.
//
// UV.x runs along the flow, head to tail, in metres; UV.y across it, 0..1.

#include "flow.gdshaderinc"

uniform vec3 main_color : source_color = vec3(0.08, 0.34, 0.78);
uniform vec3 foam_color : source_color = vec3(0.92, 0.96, 1.0);
uniform vec3 dark_color : source_color = vec3(0.04, 0.16, 0.42);
// Metres a second the lines run back along it.
uniform float flow = 5.0;
// 0 whole, 1 gone. It draws out into threads and the threads into drops.
uniform float wear = 0.0;
uniform float seed = 0.0;
// How wide the drawn edge is, 0..1.
uniform float line = 0.20;
// How many lines there are across it.
uniform float lanes = 3.2;

varying vec3 world_up;
varying vec3 runs;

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
	runs = path_count < 2 ? vec3(0.0) : (MODELVIEW_MATRIX * vec4(path_run(UV.x), 0.0)).xyz;
	path_bend(VERTEX, NORMAL, UV, UV2, COLOR);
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
	// Twenty pictures a second, like every other drawn effect.
	float now = floor(TIME * 20.0) / 20.0;
	float along = UV.x + now * flow;
	// Where it is across the body: as the eye sees it on a round one, by the
	// mesh on a sheet.
	float side = (UV.y * 2.0 - 1.0) * 2.4;
	if (dot(runs, runs) > 0.0) {
		vec3 across = cross(runs, VIEW);
		side = dot(across, across) > 0.0001 ? dot(n, normalize(across)) : 0.0;
	}
	float lane = side * lanes + (noise(vec2(along * 0.45, seed)) - 0.5) * 1.3 + seed;
	float streak = noise(vec2(along * 0.24, lane)) * 0.62 + noise(vec2(along * 0.55 + 9.0, lane * 2.0 + 3.0)) * 0.38;
	// Breaking up, it goes to threads first, then the threads to drops.
	float drops = noise(vec2(UV.x * 1.5 - now * 1.5, lane * 0.8 + seed * 3.0));
	// Right before the eye it comes apart too, or it is a blue wall.
	float worn = max(wear, 1.0 - smoothstep(0.7, 1.7, length(VERTEX)));
	float gone = worn * 1.10 - (streak * 0.62 + drops * 0.38);
	if (gone > 0.0) {
		discard;
	}
	// Three tones, soft where they meet, that lean with the flow.
	float tone = up * 0.55 + (streak - 0.5) * 0.9;
	vec3 col = mix(dark_color, main_color, smoothstep(-0.42, -0.24, tone));
	col = mix(col, mix(main_color, foam_color, 0.24), smoothstep(0.26, 0.40, tone));
	// Lines that run with it, light and then white where they are strongest.
	float room = smoothstep(line + 0.10, line + 0.34, face);
	col = mix(col, mix(main_color, foam_color, 0.52), smoothstep(0.59, 0.63, streak) * room);
	col = mix(col, foam_color, smoothstep(0.69, 0.72, streak) * room);
	// The drawn edge.
	col = mix(col, dark_color, 1.0 - smoothstep(line - 0.03, line + 0.03, face));
	float froth = noise(vec2(UV.x * 5.0 + now * flow * 0.6, lane * 2.6)) * 0.55 + streak * 0.45;
	float foam = step(1.0 - COLOR.r, froth + COLOR.r * 0.22);
	foam = max(foam, step(-0.035, gone) * step(0.02, worn));
	ALBEDO = mix(col, foam_color, foam);
}
