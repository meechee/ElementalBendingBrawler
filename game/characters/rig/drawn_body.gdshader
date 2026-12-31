shader_type spatial;
render_mode ambient_light_disabled, specular_disabled;
// Paint for the fighters' bodies. Two flat tones with one clean edge, the way
// a cel is painted, and a third, lighter one where a form faces the light
// squarely.
//
// Two sets of normals come with every body mesh. NORMAL is the real surface
// and only the ink line uses it. TANGENT holds the drawing normals: the same
// form with its small bumps taken out, so a shirt makes one shadow shape and
// not a dozen slivers. (Tangents are skinned with the bones; a custom channel
// would not be.)
//
// CUSTOM0 is where each vertex sits in the resting pose. Brushwork is looked
// up there, so the paint stays on the body when the body moves.
//
// COLOR.g pushes a vertex towards shadow (below 0.5) or light (above): the
// underside of a chin or the inside of a sleeve is dark whatever the light
// does. COLOR.b is how much of the rim light it takes: none on hanging cloth,
// where a whole fold can turn edge-on at once.

uniform vec3 base_color : source_color = vec3(0.8);
uniform vec3 shadow_color : source_color = vec3(0.4);
uniform vec3 light_color : source_color = vec3(0.9);
// Where the shadow starts, as the cosine to the key light.
uniform float band_edge = 0.08;
uniform float band_soft = 0.016;
// Where the light tone starts. Above 1 there is none.
uniform float light_edge = 2.0;
uniform vec3 key_dir = vec3(0.45, 0.8, 0.4);
uniform vec3 rim_color : source_color = vec3(1.0, 0.93, 0.76);
uniform float rim_width = 0.0;
// How far the brush strays from a perfect edge, and how uneven the paint is.
uniform float brush_edge = 0.05;
uniform float brush_tone = 0.030;
// Metres this surface is drawn in front of where it is: for patches that lie
// on another surface.
uniform float pull = 0.0;
// The drawing a hit lands on: the outline burns this colour from the inside
// and the lit planes glow, while the shadows and the colours stay, so nobody
// ever loses sight of who was hit.
uniform vec3 flash_color : source_color = vec3(1.0);
uniform float flash = 0.0;

varying vec3 key_view;
varying vec3 rest;
varying vec3 draw_normal;
varying float bias;
varying float rim_share;

float hash(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.x + p.y) * p.z);
}

float brush(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y),
		f.z);
}

void vertex() {
	key_view = (VIEW_MATRIX * vec4(key_dir, 0.0)).xyz;
	rest = CUSTOM0.xyz;
	draw_normal = MODELVIEW_NORMAL_MATRIX * TANGENT;
	bias = (COLOR.g - 0.5) * 2.0;
	rim_share = COLOR.b;
	// POSITION has to be written every time: a shader that mentions it gets no
	// position from the engine.
	vec4 at = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec4 clip = PROJECTION_MATRIX * at;
	vec4 near = PROJECTION_MATRIX * vec4(at.xyz * (1.0 - pull / max(length(at.xyz), 0.05)), 1.0);
	POSITION = vec4(clip.xy, near.z / near.w * clip.w, clip.w);
}

void fragment() {
	vec3 n = normalize(draw_normal);
	vec3 key = normalize(key_view);
	// Strokes run down a form more than across it.
	float stroke = brush(rest * vec3(30.0, 9.0, 30.0)) * 0.7 + brush(rest * vec3(75.0, 22.0, 75.0)) * 0.3;
	float grain = brush(rest * vec3(9.0, 5.0, 9.0) + 7.3);
	float facing = dot(n, key) + bias + (stroke - 0.5) * brush_edge;
	float lit = smoothstep(band_edge - band_soft, band_edge + band_soft, facing);
	float high = smoothstep(light_edge - 0.02, light_edge + 0.02, facing);
	vec3 paint = mix(shadow_color, base_color, lit);
	paint = mix(paint, light_color, high);
	// The tone drifts a little inside each area, darker towards the shadow's
	// edge, so no area is a dead flat fill.
	paint *= 1.0 + (grain - 0.5) * 2.0 * brush_tone + lit * (clamp(facing, 0.0, 1.0) - 0.55) * 0.10;
	// Light wrapping round from behind, on the side away from the key: the
	// edge that lifts a figure off the wall.
	float edge = 1.0 - max(dot(n, VIEW), 0.0);
	float away = smoothstep(-0.15, 0.35, dot(normalize(n.xy + vec2(0.0001)), -normalize(key.xy + vec2(0.0001))));
	float rim = smoothstep(1.0 - rim_width - 0.02, 1.0 - rim_width + 0.02, edge) * step(0.001, rim_width) * max(away, 0.0);
	paint = mix(paint, rim_color, rim * 0.80 * rim_share);
	float burn = smoothstep(0.40, 0.46, edge + (stroke - 0.5) * 0.30) * flash;
	paint = mix(paint * (1.0 + 0.45 * lit * flash), flash_color, burn * 0.92);
	ALBEDO = vec3(0.0);
	EMISSION = paint;
}

void light() {
	// All of the light is decided above, against the fighter's own key light.
	// The arena's sun still throws the fighter's shadow on the floor, but it
	// does not break up the drawing. A flame or an element effect warms
	// whoever stands inside its ring.
	if (!LIGHT_IS_DIRECTIONAL) {
		float near = smoothstep(0.105, 0.125, ATTENUATION);
		DIFFUSE_LIGHT += LIGHT_COLOR * near * 0.05;
	}
}
