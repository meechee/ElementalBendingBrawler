shader_type spatial;
render_mode ambient_light_disabled, specular_disabled;
// Painted stone, and with other colours painted timber, brick and leaf. The
// models carry what the painter needs to know at every corner (see
// art/arena/stonekit.py): the tone of each stone, which edges catch light,
// how tucked away a spot is, where moss would grow. This lays brushwork from
// one texture over that. There is no outline: backdrop stone never has one,
// and cover gets its line from the separate Line mesh.

#include "shade.gdshaderinc"

uniform sampler2D brush : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 dark : source_color = vec3(0.80, 0.67, 0.48);
uniform vec3 mid : source_color = vec3(0.87, 0.75, 0.56);
uniform vec3 pale : source_color = vec3(0.94, 0.84, 0.65);
uniform vec3 lip_light : source_color = vec3(0.985, 0.915, 0.745);
uniform vec3 lip_dark : source_color = vec3(0.56, 0.45, 0.36);
uniform vec3 moss : source_color = vec3(0.62, 0.62, 0.38);
uniform vec3 moss_dark : source_color = vec3(0.47, 0.49, 0.31);
// Brush textures per metre.
uniform float brush_scale = 0.30;
uniform float dabs = 0.42;
uniform float broad = 0.40;
uniform float streaks = 0.30;
uniform float cracks = 0.55;
uniform float worn_rim = 0.45;
uniform float tucked = 0.85;
uniform float growth = 1.0;
// Old water lines on the cistern wall, metres up. 0 = none.
uniform float tide = 0.0;
uniform vec3 stain : source_color = vec3(0.70, 0.60, 0.47);
// Floor only: how far the sand and scorch of the middle reach.
uniform float floor_wear = 0.0;
uniform float sun_graze = 0.16;
// Light bounced off the sunlit floor into the shade, strongest low down.
uniform float bounce = 0.16;
// Brighter shade for places light still filters into, like the stands.
uniform vec3 shade_lift = vec3(1.0);
uniform float haze_from = 14.0;
uniform float haze_to = 70.0;
uniform float haze_most = 0.34;

varying vec3 world_pos;
varying vec3 world_normal;
varying float lift;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec2 around = vec2(atan(world_pos.x, world_pos.z) * 18.4, world_pos.y);
	vec2 place = abs(world_normal.y) > 0.6 ? world_pos.xz : around;
	vec3 b = texture(brush, UV * brush_scale).rgb;
	vec3 wide = texture(brush, place * 0.047 + 0.31).rgb;

	float tone = COLOR.r + (b.r - 0.5) * dabs + (wide.r - 0.5) * broad;
	vec3 col = mix(dark, mid, smoothstep(0.27, 0.37, tone));
	col = mix(col, pale, smoothstep(0.58, 0.69, tone));
	col = mix(col, pale, smoothstep(0.45, 0.8, b.g) * streaks * smoothstep(0.2, 0.6, tone));

	// Rims rubbed pale, unevenly.
	float rim = 1.0 - UV2.x;
	col = mix(col, lip_light, smoothstep(0.78, 0.95, rim + (b.r - 0.5) * 0.8) * worn_rim);
	float crack = smoothstep(0.35, 0.65, b.b) * cracks * step(0.35, fract(UV2.y * 7.3));
	col = mix(col, lip_dark, crack);

	if (tide > 0.0) {
		float ragged = (wide.r - 0.5) * 1.5 + (b.r - 0.5) * 0.25;
		float low = 1.0 - smoothstep(-0.05, 0.05, world_pos.y - tide - ragged);
		float high = 1.0 - smoothstep(-0.07, 0.07, world_pos.y - tide * 2.3 - ragged * 1.2);
		float runs = smoothstep(0.55, 0.75, texture(brush, vec2(world_pos.y * 0.012 + 0.2, around.x * 0.16)).g)
			* smoothstep(5.6, 3.0, world_pos.y);
		col = mix(col, stain, clamp(low * 0.34 + high * 0.20 + runs * 0.30, 0.0, 0.6));
	}
	if (floor_wear > 0.0) {
		float r = length(world_pos.xz);
		// Pale where a hundred years of feet have been, soot by the brazier.
		float path = smoothstep(0.42, 0.62, wide.r + 0.12 - abs(r - 6.5) * 0.03);
		col = mix(col, pale, path * 0.30 * floor_wear);
		float soot = smoothstep(2.6, 0.9, r + (b.r - 0.5) * 1.5);
		col = mix(col, lip_dark, soot * 0.34 * floor_wear);
		float damp = smoothstep(14.2, 15.4, r + (wide.r - 0.5) * 2.4) * (1.0 - smoothstep(16.9, 18.4, r));
		col = mix(col, stain, damp * 0.42 * floor_wear);
	}

	// Edges: the side that catches light, and the side that falls away.
	col = mix(col, lip_light, smoothstep(0.56, 0.85, COLOR.g) * 0.85);
	col = mix(col, lip_dark, (1.0 - smoothstep(0.12, 0.44, COLOR.g)) * 0.80);

	// Tucked-away places, in two flat steps rather than a gradient.
	float open_sky = COLOR.b + (b.r - 0.5) * 0.24;
	float deep = (1.0 - smoothstep(0.50, 0.58, open_sky)) * 0.5 + (1.0 - smoothstep(0.26, 0.34, open_sky)) * 0.5;
	col = mix(col, col * vec3(0.72, 0.67, 0.63), deep * tucked);
	col *= mix(0.30, 1.0, smoothstep(0.02, 0.16, COLOR.b));

	float grow = COLOR.a * 0.9 + (wide.r - 0.5) * 0.75 + (b.r - 0.5) * 0.45 + rim * 0.10;
	float leaf = smoothstep(0.44, 0.50, grow) * growth;
	col = mix(col, mix(moss_dark, moss, smoothstep(0.35, 0.6, b.r + (COLOR.g - 0.5) * 0.4)), leaf * 0.72);

	float far = clamp((length(VERTEX) - haze_from) / (haze_to - haze_from), 0.0, 1.0);
	col = mix(col, HAZE_COLOR * HAZE_COLOR, far * haze_most);
	ALBEDO = col;
	lift = bounce * (1.0 - smoothstep(0.0, 4.5, world_pos.y)) + far * haze_most * 0.35;
}

void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		float facing = dot(NORMAL, LIGHT);
		float sun = sun_edge(ATTENUATION, facing, sun_graze);
		vec3 shade = SHADE * shade_lift * (1.0 + lift * vec3(1.5, 1.3, 1.0));
		// A second, gentler step for faces the sun only half reaches.
		float full = mix(0.90, 1.0, smoothstep(0.40, 0.44, facing));
		DIFFUSE_LIGHT += mix(min(shade, vec3(1.0)), vec3(full), sun);
	} else {
		DIFFUSE_LIGHT += LIGHT_COLOR * flame_bands(ATTENUATION) * 0.012;
	}
}
