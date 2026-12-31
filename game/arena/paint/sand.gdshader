shader_type spatial;
render_mode ambient_light_disabled, specular_disabled;
// The fighting floor: packed sand laid on in broad strokes, the marks old
// fights left on it, and the black and white disc of cracked plaster in the
// middle. The marks come from floor.webp (art/arena/paint_textures.py),
// which holds distances, so their edges stay clean however close the camera
// is. Everything is flat: the stones round the disc are painted on.

#include "shade.gdshaderinc"

uniform sampler2D brush : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D marks : repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D cracks : repeat_enable, filter_linear_mipmap_anisotropic;
// Half the width of floor.webp, in metres (FLOOR_HALF in paint_textures.py).
uniform float reach = 15.9;

uniform vec3 dark : source_color = vec3(0.725, 0.520, 0.305);
uniform vec3 mid : source_color = vec3(0.810, 0.612, 0.375);
uniform vec3 pale : source_color = vec3(0.850, 0.670, 0.440);
uniform vec3 scuff : source_color = vec3(0.900, 0.750, 0.535);
// Damp, trodden sand in big soft patches, deepest out by the kerb.
uniform vec3 ochre : source_color = vec3(0.635, 0.415, 0.215);
uniform vec3 skid : source_color = vec3(0.560, 0.365, 0.200);
uniform vec3 skid_deep : source_color = vec3(0.360, 0.222, 0.130);
uniform vec3 pebble : source_color = vec3(0.215, 0.168, 0.135);
uniform vec3 pebble_lit : source_color = vec3(0.400, 0.325, 0.245);

uniform vec3 white : source_color = vec3(0.925, 0.875, 0.775);
uniform vec3 white_low : source_color = vec3(0.850, 0.775, 0.640);
uniform vec3 white_crack : source_color = vec3(0.560, 0.460, 0.340);
uniform vec3 black : source_color = vec3(0.200, 0.178, 0.152);
uniform vec3 black_high : source_color = vec3(0.262, 0.238, 0.205);
uniform vec3 black_crack : source_color = vec3(0.095, 0.085, 0.085);
// A few cracks in the black half still have fire in them. Only a few: hot
// floor is something the fight makes, and must not be mistaken for this.
uniform vec3 ember : source_color = vec3(0.900, 0.300, 0.070);
uniform float disc = 5.9;
// Which way the light half faces, in turns.
uniform float disc_turn = 0.0;
// Along the floor, towards the sun.
uniform vec2 sunward = vec2(-0.94, 0.34);

varying vec3 world_pos;
varying float glow;
varying float stir;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world_pos.xz;
	float r = length(p);
	vec3 wide = texture(brush, mat2(vec2(0.80, 0.60), vec2(-0.60, 0.80)) * p * 0.034 + 0.17).rgb;
	vec3 broad = texture(brush, mat2(vec2(0.95, 0.31), vec2(-0.31, 0.95)) * p * vec2(0.115, 0.080) + 0.4).rgb;
	vec3 fine = texture(brush, p * 0.36).rgb;

	// Sand: three tones in overlapping strokes, never a hard cut between.
	float tone = 0.5 + (wide.r - 0.5) * 0.62 + (broad.r - 0.5) * 0.46 + (fine.r - 0.5) * 0.26;
	vec3 sand = mix(dark, mid, smoothstep(0.20, 0.38, tone));
	sand = mix(sand, pale, smoothstep(0.54, 0.74, tone));
	sand = mix(sand, scuff, smoothstep(0.45, 0.85, broad.g) * 0.16);
	sand = mix(sand, dark, smoothstep(0.55, 0.9, fine.b) * 0.30);

	// Patches with soft edges, few where most of the fighting is, and the
	// whole floor sinking into them towards the kerb.
	vec3 drift = texture(brush, mat2(vec2(0.45, 0.89), vec2(-0.89, 0.45)) * p * 0.021 + 0.63).rgb;
	float out_ = smoothstep(6.5, 15.5, r + (wide.r - 0.5) * 3.0);
	float patch_ = smoothstep(0.50, 0.78, drift.r * 0.6 + broad.r * 0.25 + fine.r * 0.15 + out_ * 0.20);
	sand = mix(sand, ochre, patch_ * mix(0.30, 0.52, out_));
	sand *= mix(1.04, 0.93, out_);

	vec2 at = p / (reach * 2.0) + 0.5;
	vec3 m = texture(marks, at).rgb;
	float shake = (fine.r - 0.5) * 0.05;
	sand = mix(sand, scuff, cut(m.b + shake, 0.5) * 0.17);
	float worn = m.r + shake;
	// A thin lit lip on the side away from the sun, where sand was pushed up.
	float lip = texture(marks, at + sunward * 0.055 / (reach * 2.0)).r + shake;
	sand = mix(sand, scuff, cut(lip, 0.5) * (1.0 - cut(worn, 0.5)) * 0.8);
	sand = mix(sand, skid, cut(worn, 0.5) * 0.88);
	sand = mix(sand, skid_deep, cut(worn - (broad.g - 0.2) * 0.05, 0.575) * 0.75);
	// Swept darker against the kerb.
	sand = mix(sand, skid, smoothstep(14.1, 15.7, r + (broad.r - 0.5) * 2.0) * 0.62);

	// The disc. `side` is below 0 on the white half.
	vec4 c = texture(cracks, p * 0.42);
	float a = disc_turn * TAU;
	vec2 q = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * vec2(p.x, -p.y) / disc;
	float flake = (c.b - 0.5) * 0.030 + (fine.r - 0.5) * 0.016;
	float up = length(q - vec2(0.0, 0.5));
	float down = length(q + vec2(0.0, 0.5));
	float side = max(min(q.x, up - 0.5), 0.5 - down);
	side = max(min(side, down - 0.155), 0.155 - up) + flake * 0.7;
	float w = max(fwidth(q.x) + fwidth(q.y), 0.0008) * 0.6;
	float is_black = smoothstep(-w, w, side);
	float gap = 1.0 - smoothstep(0.12, 0.42, c.r);
	float hair_ = 1.0 - smoothstep(0.04, 0.30, c.g);
	float stroke_ = smoothstep(0.42, 0.62, broad.r * 0.55 + fine.r * 0.25 + c.b * 0.22);
	vec3 light_half = mix(white_low, white, stroke_);
	light_half = mix(light_half, white_crack, max(gap * 1.0, hair_ * 0.62));
	vec3 dark_half = mix(black, black_high, stroke_ * 0.8);
	dark_half = mix(dark_half, black_crack, max(gap * 0.95, hair_ * 0.55));
	// Flakes lost to a hundred years of feet, most of them near the edge.
	float edge = r - disc + flake * disc * 1.6;
	float lost = step(0.965 - smoothstep(-2.4, 0.1, edge) * 0.16, c.b + (wide.r - 0.5) * 0.18) * smoothstep(0.02, 0.2, c.g);
	dark_half = mix(dark_half, black_crack, lost * 0.6);
	light_half = mix(light_half, white_crack, lost * 0.45);
	float alight = smoothstep(0.76, 0.84, wide.g * 0.45 + wide.r * 0.35 + c.b * 0.25 + (value_noise(p * 0.7 + 3.0) - 0.5) * 0.35);
	alight *= max(gap, hair_ * 0.4) * (0.75 + 0.25 * sin(DRAWING * 0.35 + p.x * 2.0));
	dark_half = mix(dark_half, ember, alight * 0.75);
	float ew = max(fwidth(r), 0.004);
	float on = 1.0 - smoothstep(-ew, ew, edge);
	vec3 col = mix(sand, mix(light_half, dark_half, is_black), on);
	// The plaster is a finger thick: a dark line round it, lost here and there.
	col = mix(col, skid_deep, smoothstep(0.075 + ew, 0.02, abs(edge - 0.025)) * 0.75);

	// Loose stones: each with a lit top and a drawn shadow.
	float cast = texture(marks, at + sunward * 0.055 / (reach * 2.0)).g;
	col *= mix(vec3(1.0), SHADE, cut(cast, 0.5) * 0.85);
	float inside = cut(m.g, 0.5);
	float top = texture(marks, at - sunward * 0.085 / (reach * 2.0)).g + shake;
	float crown = texture(marks, at + sunward * 0.050 / (reach * 2.0)).g - shake;
	vec3 rock = mix(pebble, pebble_lit, cut(top, 0.5));
	rock = mix(rock, scuff * 0.72, cut(top, 0.5) * (1.0 - cut(crown, 0.5)));
	col = mix(col, rock, inside);

	ALBEDO = col;
	// Firelight tells on the sand by the rim, and hardly on the pale plaster.
	glow = mix(0.010, 0.145, smoothstep(6.0, 13.0, r));
	stir = (broad.r - 0.5) * 0.10 + (fine.r - 0.5) * 0.05;
}

void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		DIFFUSE_LIGHT += mix(SHADE, vec3(1.0), sun_edge(ATTENUATION, dot(NORMAL, LIGHT), 0.1));
	} else {
		DIFFUSE_LIGHT += LIGHT_COLOR * flame_pool(max(ATTENUATION + stir * smoothstep(0.02, 0.12, ATTENUATION), 0.0)) * glow;
	}
}
