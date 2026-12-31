shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
// A solid body of water, drawn: deep blue with a navy underside and a drawn
// edge, lighter bands that run along it, and foam only where the mesh says
// (COLOR.r) and where it is breaking up. Nothing in it is see-through.
//
// UV.x runs along the flow, head to tail, in metres; UV.y across it, 0..1.

#include "flow.gdshaderinc"

uniform vec3 main_color : source_color = vec3(0.08, 0.34, 0.78);
uniform vec3 foam_color : source_color = vec3(0.92, 0.96, 1.0);
uniform vec3 dark_color : source_color = vec3(0.04, 0.16, 0.42);
// Metres a second the bands run back along it.
uniform float flow = 5.0;
// 0 whole, 1 gone. It breaks up into holes with foam round them.
uniform float wear = 0.0;
uniform float seed = 0.0;
// How wide the drawn edge is, 0..1.
uniform float line = 0.20;

varying vec3 world_up;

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
	vec2 at = vec2(UV.x + now * flow, UV.y * 5.0 + seed);
	float run = noise(vec2(at.x * 0.9, at.y * 1.6)) * 0.65 + noise(vec2(at.x * 2.1 + 7.0, at.y * 3.4)) * 0.35;
	float hole = noise(vec2(UV.x * 2.6 - now * 1.5, UV.y * 6.0 + seed * 3.0)) * 0.7 + run * 0.3;
	float gone = wear * 1.12 - hole;
	if (gone > 0.0) {
		discard;
	}
	float tone = up * 0.50 + (run - 0.5) * 1.15;
	vec3 col = main_color;
	col = mix(col, mix(main_color, foam_color, 0.30), step(0.36, tone));
	col = mix(col, dark_color, 1.0 - step(-0.30, tone));
	// Long lines that run with it, thick and thin, the way moving water is
	// drawn. They fade out where it is too thin to carry them.
	float lane = noise(vec2(UV.x * 0.55 + now * flow * 0.55, UV.y * 13.0 + seed * 5.0));
	float room = smoothstep(0.55, 0.85, face);
	col = mix(col, mix(main_color, foam_color, 0.45), step(0.70, lane) * step(0.4, room));
	col = mix(col, dark_color, step(lane, 0.20) * step(0.4, room) * 0.75);
	// The drawn edge.
	col = mix(col, dark_color, 1.0 - step(line, face));
	float froth = noise(vec2(UV.x * 7.0 + now * flow * 0.6, UV.y * 11.0 + seed)) * 0.6 + run * 0.4;
	float foam = step(1.0 - COLOR.r, froth + COLOR.r * 0.22);
	foam = max(foam, step(-0.085, gone) * step(0.02, wear));
	col = mix(col, foam_color, foam);
	ALBEDO = col;
}
