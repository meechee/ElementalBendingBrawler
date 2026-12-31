shader_type spatial;
render_mode ambient_light_disabled, specular_disabled, cull_disabled;
// Old cloth, stirred on the drawing clock. UV runs 0 to 1 over the piece,
// UV2.x is how free it is to move and UV2.y a number of its own.
// `torn` cuts a ragged pennant out of the sheet and paints our mark on it.

#include "shade.gdshaderinc"
#include "opening.gdshaderinc"

uniform sampler2D brush : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 cloth : source_color = vec3(0.365, 0.100, 0.080);
uniform vec3 fold_dark : source_color = vec3(0.255, 0.062, 0.060);
uniform vec3 faded : source_color = vec3(0.480, 0.160, 0.118);
uniform vec3 mark : source_color = vec3(0.700, 0.570, 0.420);
uniform vec3 ink : source_color = vec3(0.100, 0.045, 0.045);
uniform float torn = 1.0;
uniform float sway = 0.10;
uniform float phase = 0.0;
uniform float haze_most = 0.06;

varying float id;
varying vec3 world_pos;

void vertex() {
	id = UV2.y;
	float t = DRAWING / 12.0;
	float gust = 0.55 + 0.45 * sin(t * 0.7 + phase + id * 5.0);
	float wave = sin(t * 2.6 + phase + id * 9.0 - UV.y * 3.0 + UV.x * 1.6) + 0.45 * sin(t * 4.3 + id * 17.0 - UV.y * 5.0);
	VERTEX += NORMAL * wave * sway * gust * UV2.x;
	VERTEX.y += 0.4 * wave * sway * gust * UV2.x * UV2.x;
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 b = texture(brush, UV * vec2(0.24, 0.40) + id * 7.0 + phase).rgb;
	// Strung over the rim, it makes way with the rim, or it hangs down into
	// the top of the picture.
	if (opening(world_pos, CAMERA_POSITION_WORLD) > -0.6 + (b.r - 0.5) * 0.5) {
		discard;
	}
	float hang = UV.y * 3.0;
	float folds = sin(UV.x * 15.0 + hang + b.r * 2.4 + id * 11.0);
	vec3 col = mix(cloth, fold_dark, smoothstep(0.30, 0.62, folds) * (0.35 + 0.65 * UV.y));
	col = mix(col, faded, smoothstep(0.35, 0.75, -folds) * smoothstep(0.42, 0.6, b.r) * 0.75);
	if (torn > 0.5) {
		// The foot of the cloth: long tails, one longer than the others.
		float n = value_noise(vec2(UV.x * 9.0 + id * 40.0, 1.0)) * 0.10 + value_noise(vec2(UV.x * 27.0 + id * 90.0, 4.0)) * 0.05;
		float peak = 0.22 + 0.56 * id;
		float tail = 1.0 - abs(UV.x - peak) * (0.62 + 0.55 * fract(id * 5.0));
		float second = 0.86 - abs(UV.x - fract(peak + 0.45)) * 1.5;
		float foot = max(tail, second) - n - UV.y;
		float side_ = 0.02 + UV.y * 0.05 + (value_noise(vec2(UV.y * 11.0, id * 60.0)) - 0.4) * 0.05 * smoothstep(0.1, 0.4, UV.y);
		float cut_ = min(foot, min(UV.x, 1.0 - UV.x) - side_);
		// A hole or two worn through.
		vec2 h = vec2(UV.x - fract(id * 13.0) * 0.6 - 0.2, (UV.y - 0.62 - 0.2 * fract(id * 29.0)) * 1.5);
		cut_ = min(cut_, length(h) + (value_noise(UV * 24.0 + id) - 0.5) * 0.06 - 0.045 * step(0.45, fract(id * 3.0)));
		vec2 q = (UV - vec2(0.5, 0.33)) * vec2(1.0, 1.62) / 0.29;
		float m = stones_mark(vec2(q.x, -q.y)) - (b.g * 0.10 + (b.r - 0.5) * 0.16);
		float mw = max(fwidth(q.x), 0.01);
		col = mix(col, mix(mark, mark * 0.62, smoothstep(0.30, 0.62, folds)), smoothstep(-mw, mw, m) * 0.78);
		float w = max(fwidth(cut_), 0.001);
		col = mix(col, ink, 1.0 - smoothstep(w * 1.2, w * 2.2, cut_));
		ALPHA = smoothstep(-w * 0.5, w * 0.5, cut_);
		ALPHA_SCISSOR_THRESHOLD = 0.5;
	}
	float far = clamp((length(VERTEX) - 14.0) / 56.0, 0.0, 1.0);
	ALBEDO = mix(col, HAZE_COLOR * HAZE_COLOR, far * haze_most);
}

void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		// Thin cloth: the side away from the sun still glows a little.
		float sun = smoothstep(0.42, 0.58, ATTENUATION) * smoothstep(0.02, 0.06, dot(NORMAL, LIGHT));
		DIFFUSE_LIGHT += mix(SHADE * 1.35, vec3(1.0), sun);
	} else {
		DIFFUSE_LIGHT += LIGHT_COLOR * flame_pool(ATTENUATION) * 0.02;
	}
}
