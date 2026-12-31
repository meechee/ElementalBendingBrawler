shader_type spatial;
render_mode ambient_light_disabled, specular_disabled, cull_disabled;
// Canvas: sun-bleached on top, glowing where the light comes through it,
// with sewn strips and folds that gather where it is tied. It lifts and
// drops on the drawing clock. UV2.x is how free the cloth is to move.

#include "shade.gdshaderinc"

uniform sampler2D brush : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 cloth : source_color = vec3(0.855, 0.757, 0.592);
uniform vec3 stripe : source_color = vec3(0.780, 0.640, 0.470);
// Strips to one colour change. 0 = plain.
uniform float stripes = 0.0;
uniform float strip_count = 9.0;
uniform float awning = 1.0;
uniform float sway = 0.12;
uniform float phase = 0.0;
uniform float haze_most = 0.30;

varying float upper;
varying vec3 world_pos;

void vertex() {
	float t = DRAWING / 12.0;
	float gust = 0.6 + 0.4 * sin(t * 0.7 + phase * 1.7);
	float wave = sin(t * 2.3 + phase + UV.x * 0.9 - UV.y * 1.3) + 0.5 * sin(t * 3.7 + phase * 2.0 + UV.x * 2.1);
	VERTEX.y += wave * sway * gust * UV2.x * awning;
	VERTEX += NORMAL * wave * sway * gust * UV2.x * (1.0 - awning);
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	upper = step(0.0, (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y);
	vec3 b = texture(brush, UV * vec2(0.32, 0.30) + phase).rgb;
	vec3 col = cloth;
	if (stripes > 0.0) {
		col = mix(cloth, stripe, step(0.5, fract(UV.x / stripes)));
	}
	col *= mix(0.90, 1.04, smoothstep(0.35, 0.6, b.r));
	// Seams between strips, and one stitched patch in a few of them.
	float seam = abs(fract(UV.x) - 0.5);
	col = mix(col, col * 0.80, smoothstep(0.470, 0.482, seam) * awning);
	float id = hash1(floor(UV.x) + phase * 3.0);
	vec2 q = vec2(fract(UV.x), UV.y) - vec2(0.5, 1.0 + id * 1.8);
	float patch_ = step(abs(q.x), 0.27) * step(abs(q.y), 0.33) * step(0.72, id) * awning;
	col = mix(col, stripe * 1.06, patch_ * 0.8);
	// Folds: drawn as strokes that fan out from the two tied corners.
	if (awning > 0.5) {
		float s = min(UV.x, strip_count - UV.x);
		float fan = atan(UV.y + 0.05, s * 0.75 + 0.05);
		float reach = exp(-0.55 * length(vec2(s * 0.75, UV.y)));
		float fold = smoothstep(0.15, 0.45, sin(fan * 17.0 + b.r * 1.5)) * smoothstep(0.08, 0.30, reach);
		col = mix(col, col * 0.70, fold);
		col = mix(col, min(col * 1.10, vec3(1.0)), smoothstep(0.5, 0.8, -sin(fan * 17.0 + b.r * 1.5)) * smoothstep(0.12, 0.35, reach));
		// One stitched line above the hem.
		col = mix(col, col * 0.66, step(UV.y, 0.05) * step(0.0, UV.y));
		// The hem's own hanging folds.
		col = mix(col, col * 0.84, smoothstep(0.2, 0.5, sin(UV.x * 9.0 + b.r * 2.0)) * step(UV.y, 0.0));
	} else {
		float fold = smoothstep(0.2, 0.5, sin(UV.x * 21.0 + UV.y * 3.0 + b.r)) * UV2.x;
		col = mix(col, col * 0.80, fold);
		col = mix(col, stripe, step(0.86, UV.y) * step(UV.y, 0.92) + step(0.95, UV.y) * step(UV.y, 0.97));
	}
	float far = clamp((length(VERTEX) - 14.0) / 56.0, 0.0, 1.0);
	ALBEDO = mix(col, HAZE_COLOR * HAZE_COLOR, far * haze_most);
}

void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		// From below the sun shows through the weave, warm and even.
		vec3 through = vec3(0.70, 0.55, 0.42);
		float sun = smoothstep(0.42, 0.58, ATTENUATION);
		vec3 top = mix(SHADE, vec3(1.0), sun);
		vec3 hung = mix(SHADE, vec3(1.0), sun * smoothstep(0.1, 0.14, dot(NORMAL, LIGHT)));
		if (awning < 0.5) {
			DIFFUSE_LIGHT += hung;
		} else if (UV.y < 0.0) {
			// The hem hangs: sunlit if it faces the sun, glowing if not. Its own
			// ripples are too fine for the shadow map, so shadows are left out.
			DIFFUSE_LIGHT += mix(through, vec3(0.97), smoothstep(0.1, 0.14, dot(NORMAL, LIGHT)));
		} else {
			DIFFUSE_LIGHT += mix(through, top, upper);
		}
	} else {
		DIFFUSE_LIGHT += LIGHT_COLOR * flame_bands(ATTENUATION) * 0.016;
	}
}
