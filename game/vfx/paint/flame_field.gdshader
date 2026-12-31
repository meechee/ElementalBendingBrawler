shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled, depth_draw_never, depth_test_disabled, blend_premul_alpha;
// One fire, drawn as a painter would draw it: every lick of flame a fighter
// has in the air at this moment melts into one outline, and the ember edge,
// the orange, the yellow and the pale heart all follow that one outline.
// A lick is a drop: round at its foot, and running out in a hooked point the
// way it is going. FlameField moves them; nothing here is a texture.
//
// It is drawn on the inside of a box round the licks. Each pixel looks along
// its own line of sight and asks every lick how deep inside it that line runs.

const int MOST = 64;
// Foot of the lick and how thick it is there; its tip and how hot it is.
uniform vec4 feet[64];
uniform vec4 tips[64];
// How it bends (metres to a side at the tip), how worn it is, its own number.
uniform vec4 marks[64];
uniform int count = 0;
// Where the owner's head is, and how far round it stays free. 0: nobody.
uniform vec4 head = vec4(0.0);
uniform float clock = 0.0;
uniform float glow = 0.05;
uniform vec3 main_color : source_color = vec3(0.94, 0.42, 0.10);
uniform vec3 warm_color : source_color = vec3(0.98, 0.62, 0.16);
uniform vec3 core_color : source_color = vec3(1.0, 0.83, 0.28);
uniform vec3 hot_color : source_color = vec3(1.0, 0.96, 0.76);
uniform vec3 dark_color : source_color = vec3(0.56, 0.13, 0.05);
uniform sampler2D depth_texture : hint_depth_texture, repeat_disable, filter_nearest;

varying vec3 at_world;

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
	at_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 eye = CAMERA_POSITION_WORLD;
	vec3 look = normalize(at_world - eye);
	float sum = 0.0;
	float heat = 0.0;
	float grain = 0.0;
	float far = 0.0;
	float air = 0.0;
	for (int i = 0; i < count; i++) {
		vec3 foot = feet[i].xyz - eye;
		float away = dot(foot, look);
		vec3 p = look * away - foot;
		float r = feet[i].w;
		vec3 run = tips[i].xyz - feet[i].xyz;
		float reach = length(run) + r * 2.0;
		float near2 = dot(p, p);
		if (away < 0.2 || near2 > reach * reach * 1.7) {
			continue;
		}
		run -= look * dot(run, look);
		float len = max(length(run), 0.001);
		vec3 e = run / len;
		// End on it has no length to speak of and is a round flame.
		len = max(len, r * 1.1);
		vec3 n = cross(look, e);
		float x = dot(p, e);
		float y = dot(p, n);
		float u = clamp(x / len, 0.0, 1.0);
		vec4 mark = marks[i];
		y += mark.x * (u * u + 0.7 * u * u * u * u) + sin(u * 5.0 - clock * 11.0 + mark.z * 6.3) * 0.10 * len * u;
		float fine = noise(vec2(x / r * 0.62 - clock * 6.0, y / r * 1.9 + mark.z * 31.0));
		// Broad a third of the way up, then a hollow curve to the point.
		float wide = r * (x < 0.0 ? sqrt(max(1.0 - x * x / (r * r), 0.0)) : pow(1.0 - u, 0.85) * (1.0 + 0.9 * u * (1.0 - u)));
		wide *= 0.80 + 0.45 * fine;
		// A big flame has tongues down its sides, leaning the way it burns; one
		// smooth outline that size looks like a thing, not a fire.
		float side = (x - abs(y) * 1.5) / (0.62 * r + 0.12) - clock * 3.0 + mark.z * 7.0 + sign(y) * 0.37;
		// Unevenly spaced, some long and some hardly there, or it is a saw.
		side += 1.1 * noise(vec2(side * 0.55, mark.z * 19.0));
		float tongue = fract(side);
		float big = 0.25 + 0.75 * hash(vec2(floor(side), floor(mark.z * 97.0)));
		wide *= 1.0 + smoothstep(0.22, 0.5, r) * step(0.0, x) * (0.72 * big * pow(1.0 - tongue, 1.4) * smoothstep(0.0, 0.16, tongue) - 0.10);
		// Coming at the lens it thins out: it may never fill the picture.
		wide = min(wide, away * 0.095) * smoothstep(1.0, 4.2, away);
		float k = wide > 0.001 ? 1.0 - abs(y) / wide : 0.0;
		air += max(1.0 - near2 / (reach * reach * 0.8), 0.0) * tips[i].w * (1.0 - mark.y);
		k -= mark.y * (0.15 + 1.05 * fine);
		if (k <= 0.0) {
			continue;
		}
		// High powers: where licks meet they join, they do not pile up.
		k = min(k, 1.0);
		k *= k * k;
		sum += k;
		heat += k * tips[i].w;
		grain += k * fine;
		far += k * (away + clamp(dot(tips[i].xyz - feet[i].xyz, look), -r, r) * u);
	}
	float deep = min(pow(sum, 0.3333), 1.25);
	float share = max(sum, 0.00001);
	heat /= share;
	grain /= share;
	far /= share;

	// What stands in front of it hides it.
	float d = texture(depth_texture, SCREEN_UV).r;
	vec4 back = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, d, 1.0);
	float wall = length(back.xyz / back.w);
	float shown = smoothstep(-0.015, 0.015, wall - far + 0.10);
	// Nothing over the face, and nothing filling the lens.
	if (head.w > 0.0) {
		vec3 h = head.xyz - eye;
		float ha = dot(h, look);
		float off = length(look * ha - h);
		deep -= (1.0 - smoothstep(head.w * 0.5, head.w * 1.8, off)) * step(far, ha + 0.1) * 0.8;
	}
	deep -= 1.0 - smoothstep(0.8, 1.9, far);

	float px = clamp(fwidth(deep), 0.004, 0.25);
	float inside = smoothstep(0.10 - px * 0.5, 0.10 + px * 0.5, deep) * shown * step(0.0001, sum);
	float v = deep * (0.30 + 0.62 * heat) + (grain - 0.55) * 0.62;
	float soft = clamp(fwidth(v), 0.004, 0.08);
	// The edge line swells where the flame is thick and is gone at the tips.
	vec3 col = mix(dark_color, main_color, smoothstep(0.17 - px * 0.5, 0.17 + px * 0.5, deep + (grain - 0.5) * 0.08));
	col = mix(col, warm_color, smoothstep(0.36 - soft, 0.36 + soft, v));
	col = mix(col, core_color, smoothstep(0.55 - soft, 0.55 + soft, v));
	col = mix(col, hot_color, smoothstep(0.93 - soft, 0.93 + soft, v));
	float halo = min(air * 0.35, 1.0);
	halo = halo * halo * glow * (1.0 - inside) * smoothstep(-1.0, 1.0, wall - length(at_world - eye) + 40.0);
	ALBEDO = col * inside + main_color * halo;
	ALPHA = inside;
}
