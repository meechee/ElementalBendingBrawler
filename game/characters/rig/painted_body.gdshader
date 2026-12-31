shader_type spatial;
render_mode ambient_light_disabled, specular_disabled;
// Paint for a generated body: the look of a drawn frame. Every part is one
// flat colour with one crisp shadow tone, and thin even lines run along the
// borders and down the creases.
//
// Nothing here is a picture. `pairs` says which part a spot belongs to and
// which one it borders on nearest by, and `field` how far away that border is
// (red, up to REACH millimetres), how far the nearest line that is drawn on
// the part (blue below the middle: a fold, a seam, a strand, up to PEN_REACH
// millimetres), where a part shines (blue above the middle), and on hung
// cloth how near a drawn fold is (green). So every colour can be changed, and
// a line is as sharp and as thin close up as across the arena.
//
// TANGENT holds the drawing normals, calmer than the surface; CUSTOM0 the
// resting place; COLOR.g pushes towards shadow, COLOR.b takes rim light, and
// COLOR.a says how far a layer is lifted: 1 not at all, 0 by 8 cm. A lifted
// layer is drawn where it is but counts as nearer, so that a skirt never
// sinks into the leg it lies on.

const int MOST = 16;
const float REACH = 8.0;
const float PEN_REACH = 3.0;

uniform sampler2D pairs : filter_nearest, repeat_disable;
uniform sampler2D field : filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 fill[MOST] : source_color;
uniform vec3 shade[MOST] : source_color;
uniform vec3 ink[MOST] : source_color;
// The light tone of a part that shines, and how readily it does: 1 is never.
uniform vec3 shine[MOST] : source_color;
uniform float shines[MOST];

// Where the shadow starts, as the cosine to the key light.
uniform float band_edge = 0.06;
uniform vec3 key_dir = vec3(0.45, 0.8, 0.4);
// Millimetres and pixels of a 1080-line picture a drawn line is wide at least.
uniform float line_mm = 1.7;
uniform float line_px = 1.25;
// Where a drawn fold on hung cloth begins.
uniform float crease_from = 0.42;
// The drawn features: six expressions on one map, laid on the head from the
// front. `face_box` is where they lie at rest: left, top, side (0 for a body
// without any) and the height that parts eyes from mouth; `brow_line` is the
// height under the brows, and nothing further back than `face_back` has any.
// Brows, eyes and mouth may come from different expressions.
uniform sampler2D faces : filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec4 face_box = vec4(0.0);
uniform float brow_line = 0.0;
uniform float face_back = 0.0;
uniform vec2 brows = vec2(0.0);
uniform vec2 eyes = vec2(0.0);
uniform vec2 mouth = vec2(0.0);
uniform int face_part = 0;
uniform vec3 white_color : source_color = vec3(0.957, 0.945, 0.918);
uniform vec3 iris_color : source_color = vec3(0.29, 0.28, 0.31);
uniform vec3 mouth_color : source_color = vec3(0.30, 0.13, 0.15);
uniform vec3 tongue_color : source_color = vec3(0.74, 0.40, 0.41);
uniform vec3 rim_color : source_color = vec3(1.0, 0.93, 0.76);
uniform float rim_width = 0.0;
uniform vec3 flash_color : source_color = vec3(1.0);
uniform float flash = 0.0;
// How much further into the light than its own border a blow burns it out.
const float GLARE = 0.54;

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
	vec3 at = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec4 clip = PROJECTION_MATRIX * vec4(at, 1.0);
	vec4 near = PROJECTION_MATRIX * vec4(at * (1.0 - (1.0 - COLOR.a) * 0.08 / max(length(at), 0.2)), 1.0);
	POSITION = vec4(clip.xy, near.z / near.w * clip.w, clip.w);
}

// The drawn features over a spot of skin.
vec3 with_face(vec3 paint, vec3 pen, float lit, float grain, vec2 dx, vec2 dy) {
	vec2 on = (face_box.xy - rest.xy) / face_box.z;
	if (rest.z > face_back || any(lessThan(on, vec2(0.004))) || any(greaterThan(on, vec2(0.996)))) {
		return paint;
	}
	vec2 cell = rest.y > brow_line ? brows : (rest.y > face_box.w ? eyes : mouth);
	vec2 sheet = vec2(1.0 / 3.0, 1.0 / 2.0);
	vec4 m = textureGrad(faces, (cell + on) * sheet, dx * sheet, dy * sheet);
	float open = clamp(m.b * 2.0, 0.0, 1.0);
	float dim = mix(0.80, 1.0, lit);
	vec3 inside = mix(mouth_color, tongue_color, smoothstep(0.62, 0.90, m.b)) * dim;
	vec3 out_paint = paint * clamp(1.0 - m.r - m.g - open, 0.0, 1.0) + white_color * mix(vec3(0.76, 0.76, 0.84), vec3(1.0), lit) * m.r
			+ iris_color * dim * m.g + inside * open;
	// From far away a mouth is thinner than a pixel. Whoever draws a small
	// figure draws it with the same pen, so the line keeps its weight.
	float bold = clamp(grain / 0.7, 1.0, 2.8);
	return mix(out_paint, pen, smoothstep(0.12 / bold, 0.88 / bold, m.a));
}

void fragment() {
	vec2 face_dx = dFdx(-rest.xy) / max(face_box.z, 0.001);
	vec2 face_dy = dFdy(-rest.xy) / max(face_box.z, 0.001);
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
	if (face_box.z > 0.0 && two.x == face_part) {
		paint = with_face(paint, pen, lit, grain, face_dx, face_dy);
	}
	float fold = smoothstep(crease_from - 0.10, crease_from + 0.10, deep);
	float mark = f.b * 2.0 - 1.0;
	float blur = max(fwidth(mark) * 0.7, 0.02);
	float glint = smoothstep(shines[two.x] - blur, shines[two.x] + blur, mark);
	paint = mix(paint, shine[two.x], glint * mix(0.45, 1.0, lit));
	// Whoever draws a small figure leaves the small folds out.
	float thin = min(wide, 0.8 * PEN_REACH);
	float line = (1.0 - smoothstep(thin - 0.5 * grain, thin + 0.5 * grain, (1.0 + min(mark, 0.0)) * PEN_REACH)) * step(mark, -0.02);
	fold = max(fold, line * (1.0 - smoothstep(3.0, 7.0, grain)));
	paint = mix(paint, pen, max(drawn, fold));

	float edge = 1.0 - max(dot(n, VIEW), 0.0);
	float away = smoothstep(-0.15, 0.35, dot(normalize(n.xy + vec2(0.0001)), -normalize(key.xy + vec2(0.0001))));
	float rim = smoothstep(1.0 - rim_width - 0.02, 1.0 - rim_width + 0.02, edge) * step(0.001, rim_width) * away;
	paint = mix(paint, rim_color, rim * 0.80 * rim_share);
	// A blow lights the figure up from the side its light comes from: a third
	// tone inside the lit one, with a drawn border. Burning in from the outline
	// instead left a blot of bare skin in the middle of an arm, like a wound.
	float glare = smoothstep(band_edge + GLARE - soft, band_edge + GLARE + soft, facing) * flash;
	// It is the paint's own colour, only much brighter: under plain light dark
	// hair and dark cloth turned grey.
	paint = mix(paint * (1.0 + 0.35 * flash), paint * 2.4 + flash_color * 0.14, glare * 0.85);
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
