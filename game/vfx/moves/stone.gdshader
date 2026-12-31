shader_type spatial;
render_mode ambient_light_disabled, specular_disabled;
// The Stonewright's rock: warm grey stone in two hard tones, crossed by bands
// of malachite. The bands are cut in the stone's own space, so they turn with
// it as it tumbles. Lighting matches toon.gdshader.

uniform vec3 base_color : source_color = vec3(0.549, 0.506, 0.447);
uniform vec3 shadow_color : source_color = vec3(0.357, 0.318, 0.345);
uniform vec3 band_color : source_color = vec3(0.184, 0.639, 0.42);
uniform vec3 band_shadow : source_color = vec3(0.118, 0.302, 0.231);
// Direction the bands are stacked along, and how far apart they are.
uniform vec3 band_axis = vec3(0.3, 1.0, 0.2);
uniform float band_every = 0.5;
// Share of that spacing the wide band fills. 0 = plain stone.
uniform float band_width = 0.2;
uniform float band_shift = 0.0;
uniform float band_edge = 0.05;
uniform float band_soft = 0.012;
uniform float sun_graze = 0.16;

// How much one facet's grey may differ from the next. The stone is shaded
// flat, so this is what lets the eye count the planes on the lit side.
uniform float facet_spread = 0.16;

varying vec3 local_pos;
varying vec3 local_normal;
varying float in_band;
varying float facet;

void vertex() {
	local_pos = VERTEX;
	local_normal = NORMAL;
}

void fragment() {
	ALBEDO = vec3(1.0);
	float along = dot(local_pos, normalize(band_axis)) / band_every + band_shift;
	// Strata wander a little; they are never ruled lines, and never waves.
	along += 0.035 * sin(dot(local_pos, vec3(7.1, 2.3, 9.4)) / max(band_every, 0.05) * 0.35);
	float f = fract(along);
	float wide = step(f, band_width);
	float thin = step(abs(f - band_width - 0.10), 0.022);
	in_band = max(wide, thin) * step(0.001, band_width);
	// One value per plane: the normal is the same all over a flat facet.
	vec3 plane = floor(normalize(local_normal) * 5.0 + 0.5);
	float pick = fract(sin(dot(plane, vec3(12.9898, 78.233, 37.719))) * 43758.5453);
	facet = 1.0 + (pick - 0.45) * facet_spread;
}

void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		float lit = smoothstep(band_edge - band_soft, band_edge + band_soft, dot(NORMAL, LIGHT));
		lit *= smoothstep(0.42, 0.58, ATTENUATION);
		lit *= smoothstep(sun_graze - band_soft, sun_graze + band_soft, dot(NORMAL, LIGHT));
		DIFFUSE_LIGHT += mix(mix(shadow_color, base_color, lit) * facet, mix(band_shadow, band_color, lit) * mix(1.0, facet, 0.5), in_band);
	} else {
		float near = smoothstep(0.105, 0.125, ATTENUATION);
		DIFFUSE_LIGHT += LIGHT_COLOR * base_color * near * 0.05;
	}
}
