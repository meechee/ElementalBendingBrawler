shader_type spatial;
render_mode ambient_light_disabled, specular_disabled, depth_draw_always;
// It writes its depth as glass too, or the faces inside a stone made of several
// lumps would be painted over the ones in front.
// Painted stone, and with other colours painted lacquer, bronze, timber and
// leaf. The models carry what the painter needs to know at every corner (see
// art/arena/stonekit.py): the tone of each stone, which edges catch light,
// how tucked away a spot is, where moss would grow. This lays brushwork from
// one texture over that. Ink lines are separate meshes, never painted here.

#include "shade.gdshaderinc"
#include "opening.gdshaderinc"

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
// How clearly worn edges catch the light. It breaks up like a dry brush.
uniform float edges = 0.85;
uniform float tucked = 0.85;
uniform float growth = 1.0;
// Old iron and old blood: reddish stains in ragged patches.
uniform float rust = 0.0;
uniform vec3 rust_col : source_color = vec3(0.440, 0.225, 0.135);
uniform vec3 rust_deep : source_color = vec3(0.215, 0.100, 0.070);
// Lacquer worn through to what is under it, most of all low down.
uniform float chips = 0.0;
uniform vec3 under : source_color = vec3(0.420, 0.405, 0.320);
// Carved scales, where COLOR.a says so. Rows of them to the metre.
uniform float scales = 0.0;
// Places on the rim that still smoulder: x, z, reach.
uniform vec3 embers[8];
uniform float burnt = 0.0;
// How strongly fire lights it.
uniform float firelit = 0.036;
// How far the light of day has gone at the top of the stands.
uniform float dusk = 0.0;
uniform float sun_graze = 0.16;
// Light bounced off the sunlit floor into the shade, strongest low down.
uniform float bounce = 0.16;
// Brighter shade for places light still filters into, like the stands.
uniform vec3 shade_lift = vec3(1.0);
// How much of the sun never gets here: the stands lie in shade all day.
uniform float gloom = 0.0;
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
	float opened = opening_of(world_pos, MODEL_MATRIX[3].xyz, CAMERA_POSITION_WORLD);
	if (opened > 0.0) {
		discard;
	}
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

	if (scales > 0.0) {
		// Overlapping scales, each a dark arc with a lit lip behind it.
		vec2 g = UV * scales;
		float blur = max(fwidth(g.x), fwidth(g.y));
		float show = COLOR.a * (1.0 - smoothstep(0.30, 0.70, blur));
		float near_ = 0.0;
		for (int i = 0; i < 2; i++) {
			vec2 h = g + vec2(float(i), 0.0);
			h.y += 0.5 * mod(floor(h.x), 2.0);
			vec2 cell = vec2(fract(h.x) + float(i), fract(h.y) - 0.5);
			near_ = max(near_, 1.0 - abs(length(cell * vec2(0.62, 1.0)) - 0.56) / 0.09);
		}
		float seed = hash2(floor(vec2(g.x, g.y + 0.5 * mod(floor(g.x), 2.0))));
		col = mix(col, mix(dark, pale, seed), 0.35 * show);
		col = mix(col, lip_dark, smoothstep(0.1, 0.6, near_) * show * 0.85);
	}
	if (chips > 0.0) {
		float low = smoothstep(2.6, 0.7, world_pos.y);
		// Long flakes that follow the grain of the wood underneath.
		vec3 grain = texture(brush, vec2(world_pos.y * 0.16 + UV2.y * 3.0, UV.x * 0.55 + 0.3)).rgb;
		float gone = grain.r * 0.55 + wide.r * 0.22 + grain.g * 0.20 + low * 0.16;
		float bare = smoothstep(0.700, 0.712, gone);
		float lip_ = smoothstep(0.672, 0.686, gone) - bare;
		col = mix(col, lip_dark, lip_ * chips * 0.8);
		col = mix(col, mix(under * 0.75, under, smoothstep(0.35, 0.6, b.g + b.r * 0.4)), bare * chips);
	}
	if (rust > 0.0) {
		float spread = wide.g * 0.35 + wide.r * 0.45 + b.r * 0.42 + fract(UV2.y * 5.7) * 0.16;
		col = mix(col, rust_col, smoothstep(0.690, 0.725, spread) * 0.62 * rust);
		col = mix(col, rust_deep, smoothstep(0.790, 0.820, spread) * 0.80 * rust);
	}
	if (burnt > 0.0) {
		float heat = 0.0;
		for (int i = 0; i < 8; i++) {
			heat = max(heat, 1.0 - distance(world_pos.xz, embers[i].xy) / max(embers[i].z * 1.25, 0.01));
		}
		heat += (b.r - 0.5) * 0.55 + (wide.r - 0.5) * 0.4;
		col = mix(col, rust_deep, smoothstep(0.24, 0.30, heat) * 0.62 * burnt);
		col = mix(col, vec3(0.012, 0.008, 0.007), smoothstep(0.52, 0.60, heat) * 0.86 * burnt);
		// The broken edges of the slabs catch the fire from the cracks, so it
		// shows from where a player stands and not only from above.
		float lick = smoothstep(0.55, 0.90, rim + (b.r - 0.5) * 0.5) * smoothstep(0.05, 0.50, heat);
		float beat = 0.82 + 0.18 * sin(DRAWING * 0.4 + world_pos.x * 1.7);
		EMISSION = mix(vec3(0.62, 0.075, 0.010), vec3(1.0, 0.30, 0.035), smoothstep(0.45, 0.85, heat)) * lick * beat * burnt;
	}

	// Edges: the side that catches light, and the side that falls away. Far
	// off a painter leaves most of them out.
	float close = mix(0.30, 1.0, 1.0 - smoothstep(14.0, 40.0, length(VERTEX)));
	col = mix(col, lip_light, smoothstep(0.56, 0.85, COLOR.g - (0.55 - b.r) * (1.0 - edges)) * edges * close);
	col = mix(col, lip_dark, (1.0 - smoothstep(0.12, 0.44, COLOR.g)) * 0.80 * close);

	// Tucked-away places, in two flat steps rather than a gradient.
	float open_sky = COLOR.b + (b.r - 0.5) * 0.24;
	float deep = (1.0 - smoothstep(0.50, 0.58, open_sky)) * 0.5 + (1.0 - smoothstep(0.26, 0.34, open_sky)) * 0.5;
	col = mix(col, col * vec3(0.72, 0.67, 0.63), deep * tucked);
	col *= mix(0.30, 1.0, smoothstep(0.02, 0.16, COLOR.b));

	float grow = COLOR.a * 0.9 + (wide.r - 0.5) * 0.75 + (b.r - 0.5) * 0.45 + rim * 0.10;
	float leaf = smoothstep(0.44, 0.50, grow) * growth * step(scales, 0.0);
	col = mix(col, mix(moss_dark, moss, smoothstep(0.35, 0.6, b.r + (COLOR.g - 0.5) * 0.4)), leaf * 0.72);

	float far = clamp((length(VERTEX) - haze_from) / (haze_to - haze_from), 0.0, 1.0);
	col = mix(col, HAZE_COLOR * HAZE_COLOR, far * haze_most);
	col *= mix(1.0, 0.64, dusk * smoothstep(2.0, 7.5, world_pos.y));
	ALBEDO = mix(col, UNDER_SEATS, behind(opened, world_pos) * 0.55);
	lift = bounce * (1.0 - smoothstep(0.0, 4.5, world_pos.y)) + far * haze_most * 0.35;
}

void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		float facing = dot(NORMAL, LIGHT);
		float sun = sun_edge(ATTENUATION, facing, sun_graze) * (1.0 - gloom);
		vec3 shade = SHADE * shade_lift * (1.0 + lift * vec3(1.5, 1.3, 1.0));
		// A second, gentler step for faces the sun only half reaches.
		float full = mix(0.90, 1.0, smoothstep(0.40, 0.44, facing));
		DIFFUSE_LIGHT += mix(min(shade, vec3(1.0)), vec3(full), sun);
	} else {
		DIFFUSE_LIGHT += LIGHT_COLOR * flame_pool(ATTENUATION) * firelit * (0.45 + 0.55 * max(dot(NORMAL, LIGHT), 0.0));
	}
}
