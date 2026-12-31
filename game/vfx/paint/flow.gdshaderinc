// A round body drawn along a line of points, bent here and not in script: one
// mesh serves every ribbon, however it moves. See Bodies.along().
//
// The mesh comes with UV.x running 0 at the head to 1 at the tail, UV.y once
// round, and UV2 the ring's own size and how far it stands out past the end,
// which rounds the ends off. A mesh with no path is left as it is.

const int PATH_MOST = 32;
// Head first: where it runs, and how thick it is there.
uniform vec4 path[32];
uniform float path_foam[32];
uniform int path_count = 0;
uniform float path_long = 1.0;
// The side the body is flat towards, and how flat: 1 is round.
uniform vec3 path_across = vec3(0.0, 1.0, 0.0);
uniform float path_flat = 1.0;
// All of it thinner by this much, as it runs out.
uniform float path_share = 1.0;

vec4 path_point(int i) {
	int last = path_count - 1;
	if (i < 0) {
		return path[0] * 2.0 - path[1];
	}
	if (i > last) {
		return path[last] * 2.0 - path[last - 1];
	}
	return path[i];
}

vec4 path_at(float at) {
	int k = clamp(int(floor(at)), 0, path_count - 2);
	float f = at - float(k);
	vec4 a = path_point(k - 1);
	vec4 b = path_point(k);
	vec4 c = path_point(k + 1);
	vec4 d = path_point(k + 2);
	return 0.5 * (2.0 * b + (c - a) * f + (2.0 * a - 5.0 * b + 4.0 * c - d) * f * f + (3.0 * b - a - 3.0 * c + d) * f * f * f);
}

// Which way it runs there, `u` 0 at the head to 1 at the tail.
vec3 path_run(float u) {
	float last = float(path_count - 1);
	vec3 way = path_at(min(u * last + 0.08, last)).xyz - path_at(max(u * last - 0.08, 0.0)).xyz;
	return dot(way, way) > 0.0000001 ? normalize(way) : vec3(0.0, 0.0, 1.0);
}

void path_bend(inout vec3 at, inout vec3 normal, inout vec2 uv, vec2 end, inout vec4 colour) {
	if (path_count < 2) {
		return;
	}
	float last = float(path_count - 1);
	float u = uv.x * last;
	vec4 here = path_at(u);
	vec3 run = path_run(uv.x);
	vec3 side = cross(run, path_across);
	side = dot(side, side) > 0.0001 ? normalize(side) : vec3(1.0, 0.0, 0.0);
	vec3 over = cross(side, run);
	float a = uv.y * TAU;
	float thick = max(here.w, 0.0) * path_share;
	at = here.xyz + ((side * cos(a) + over * sin(a) * path_flat) * end.x + run * end.y) * thick;
	normal = normalize((side * cos(a) * path_flat + over * sin(a)) * end.x + run * end.y);
	int k = clamp(int(floor(u)), 0, path_count - 2);
	colour.r = mix(path_foam[k], path_foam[k + 1], clamp(u - float(k), 0.0, 1.0));
	uv.x *= path_long;
}

// Somebody the drawing must not hide: from the top of what is kept clear to
// the bottom of it, in the world, and how far round that, metres (0 for no
// one). See Bodies.keep_clear().
uniform vec4 clear_top = vec4(0.0);
uniform vec3 clear_low = vec3(0.0);

// How much a spot, given as the camera sees it, is in front of them: 0 not at
// all, 1 right across.
float before_them(vec3 at, mat4 view) {
	if (clear_top.w <= 0.0) {
		return 0.0;
	}
	vec3 top = (view * vec4(clear_top.xyz, 1.0)).xyz;
	vec3 low = (view * vec4(clear_low, 1.0)).xyz;
	// Both ends and the spot, as they lie in the picture at their distance.
	vec2 a = top.xy;
	vec2 b = low.xy * (top.z / min(low.z, -0.1));
	vec2 p = at.xy * (top.z / min(at.z, -0.1));
	vec2 run = b - a;
	float u = clamp(dot(p - a, run) / max(dot(run, run), 0.0001), 0.0, 1.0);
	float off = distance(p, a + run * u);
	return (1.0 - smoothstep(clear_top.w * 0.7, clear_top.w * 1.25, off)) * smoothstep(0.0, 0.15, at.z - mix(top.z, low.z, u));
}
