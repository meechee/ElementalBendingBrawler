shader_type spatial;
render_mode ambient_light_disabled, specular_disabled;
// Paint for a generated body: the look of a drawn frame. Every part is one
// flat colour with one crisp shadow tone, and thin even lines run along the
// borders and down the creases.
//
// Nothing here is a picture. `pairs` says which part a spot belongs to and
// which one it borders on nearest by, and `field` how far away that border is
// (red, up to REACH millimetres) and how deep a crease the spot lies in
// (green). So every colour can be changed, and a border is as sharp and its
// line as thin close up as it is across the arena.
//
// TANGENT holds the drawing normals, calmer than the surface; CUSTOM0 the
// resting place; COLOR.g pushes towards shadow, COLOR.b takes rim light.

const int MOST = 16;
const float REACH = 8.0;

uniform sampler2D pairs : filter_nearest, repeat_disable;
uniform sampler2D field : filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 fill[MOST] : source_color;
uniform vec3 shade[MOST] : source_color;
uniform vec3 ink[MOST] : source_color;

// Where the shadow starts, as the cosine to the key light.
uniform float band_edge = 0.06;
uniform vec3 key_dir = vec3(0.45, 0.8, 0.4);
// Millimetres and pixels of a 1080-line picture a drawn line is wide at least.
uniform float line_mm = 1.7;
uniform float line_px = 1.25;
// How deep a crease has to be before it is drawn.
uniform float crease_from = 0.42;
uniform vec3 rim_color : source_color = vec3(1.0, 0.93, 0.76);
uniform float rim_width = 0.0;
uniform vec3 flash_color : source_color = vec3(1.0);
uniform float flash = 0.0;

varying vec3 key_view;
varying vec3 rest;
varying vec3 draw_normal;
varying float bias;
varying float rim_share;

void vertex() {
	key_view = (VIEW_MATRIX * vec4(key_dir, 0.0)).xyz;
	rest = CUSTOM0.xyz;
	draw_normal = MODELVIEW_NORMAL_MATRIX * TANGENT;
	bias = (COLOR.g - 0.5) * 2.0;
	rim_share = COLOR.b;
}

void fragment() {
	vec3 n = normalize(draw_normal);
	vec3 key = normalize(key_view);
	ivec2 two = ivec2(texture(pairs, UV).rg * 255.0 + 0.5);
	vec3 f = texture(field, UV).rgb;
	float far = f.r * REACH;
	float deep = f.g * 2.0 - 1.0;
	// Millimetres of the body under one pixel.
	float grain = max(length(dFdx(rest)), length(dFdy(rest))) * 1000.0;

	float facing = dot(n, key) + bias;
	float soft = max(fwidth(facing) * 0.6, 0.004);
	float lit = smoothstep(band_edge - soft, band_edge + soft, facing);

	// Where one pixel covers both sides of a border it takes some of each.
	float own = 0.5 + 0.5 * smoothstep(0.0, 0.5 * grain, far);
	vec3 paint = mix(mix(shade[two.y], fill[two.y], lit), mix(shade[two.x], fill[two.x], lit), own);
	vec3 pen = mix(ink[two.y], ink[two.x], own);

	float unit = VIEWPORT_SIZE.y / 1080.0;
	float wide = max(line_mm, line_px * unit * grain) * 0.5;
	// A part that borders on nothing near by names itself twice.
	float drawn = (1.0 - smoothstep(wide - 0.5 * grain, wide + 0.5 * grain, far)) * step(0.5, abs(float(two.x - two.y)));
	float fold = smoothstep(crease_from - 0.10, crease_from + 0.10, deep);
	paint = mix(paint, pen, max(drawn, fold));

	float edge = 1.0 - max(dot(n, VIEW), 0.0);
	float away = smoothstep(-0.15, 0.35, dot(normalize(n.xy + vec2(0.0001)), -normalize(key.xy + vec2(0.0001))));
	float rim = smoothstep(1.0 - rim_width - 0.02, 1.0 - rim_width + 0.02, edge) * step(0.001, rim_width) * away;
	paint = mix(paint, rim_color, rim * 0.80 * rim_share);
	float burn = smoothstep(0.40, 0.46, edge) * flash;
	paint = mix(paint * (1.0 + 0.45 * lit * flash), flash_color, burn * 0.92);
	ALBEDO = vec3(0.0);
	EMISSION = paint;
}

void light() {
	// All of the light is decided above, against the fighter's own key light.
	// A flame or an element effect warms whoever stands inside its ring.
	if (!LIGHT_IS_DIRECTIONAL) {
		float near = smoothstep(0.105, 0.125, ATTENUATION);
		DIFFUSE_LIGHT += LIGHT_COLOR * near * 0.05;
	}
}
