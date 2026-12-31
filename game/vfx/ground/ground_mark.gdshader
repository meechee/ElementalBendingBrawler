shader_type spatial;
render_mode ambient_light_disabled, specular_disabled, depth_draw_never;
// A mark on the arena floor, painted: wet ground, burning ground, or the
// mist that lies under a cloud of steam. The mesh
// is a flat square; everything drawn on it is made here from layered noise
// cut into hard steps, so it reads as brushwork and not as a texture. It
// takes the arena's hard cool shadow like the floor under it does.
//
// The drawn edge wanders a little either side of `radius`, which is where
// the rules say the mark ends.

uniform bool burning = false;
uniform bool mist = false;
uniform float radius = 2.0;
// 0 to 1 as the mark spreads, then 0 to 1 as it breaks up at the end.
uniform float spread = 1.0;
uniform float worn = 0.0;
uniform float seed = 0.0;
// Drawing number, so the paint moves twelve times a second.
uniform float drawing = 0.0;
uniform vec3 body_color : source_color = vec3(0.145, 0.565, 0.851);
uniform vec3 light_color : source_color = vec3(0.902, 0.984, 0.969);
uniform vec3 deep_color : source_color = vec3(0.078, 0.247, 0.431);
uniform vec3 shadow_tint : source_color = vec3(0.66, 0.64, 0.78);

varying vec2 at;

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
		mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * noise(p);
		p = p * 2.03 + vec2(17.1, 9.2);
		a *= 0.5;
	}
	return v;
}

// A hard step that is still smooth over one pixel.
float cut(float edge, float x) {
	float w = max(fwidth(x), 0.0001);
	return smoothstep(edge - w, edge + w, x);
}

void vertex() {
	at = VERTEX.xz;
}

void fragment() {
	float r = length(at);
	vec2 way = at / max(r, 0.001);
	vec2 off = vec2(seed * 7.3, seed * 3.1);
	// Broad lobes, then the ragged hairs of a brush.
	float lobes = (fbm(way * 1.25 + off) - 0.47) * 0.5;
	// Noise is looked up by direction, never by angle: an angle jumps at half
	// a turn and would leave a notch there.
	float hairs = (noise(way * 13.0 + off) - 0.5) * 0.07;
	float edge = radius * spread * (1.0 + lobes * 0.45 + hairs);
	float inside = edge - r;
	float shape = cut(0.0, inside);
	float slow = floor(drawing / 2.0) * 0.045;
	vec3 col;
	float alpha;
	if (burning) {
		// Scorched floor with embers running outward through it.
		vec2 flow = at * 1.5 - way * slow * 3.2 + off;
		float heat = fbm(flow) + 0.16 * smoothstep(0.5, 0.0, inside) - 0.06;
		col = mix(deep_color * 0.72, deep_color, cut(0.42, fbm(at * 2.1 + off)));
		col = mix(col, body_color, cut(0.505, heat));
		col = mix(col, light_color, cut(0.60, heat));
		// The burning edge is one broken stroke.
		float rim = cut(0.0, inside) * (1.0 - cut(0.10 + 0.09 * noise(way * 6.0 + slow * 4.0), inside));
		col = mix(col, body_color, rim);
		alpha = mix(0.9, 1.0, rim);
	} else if (mist) {
		// Drifting veils, and a broken double stroke where the cloud ends.
		float veil = fbm(at * vec2(0.9, 1.3) + off + vec2(slow * 1.5, -slow));
		col = mix(body_color, light_color, cut(0.5, veil));
		alpha = mix(0.16, 0.42, cut(0.5, veil));
		// The stroke thins to nothing at each gap, as a lifted brush does.
		float gaps = smoothstep(0.3, 0.62, noise(way * 2.3 + vec2(slow, seed)));
		float rim = 1.0 - cut(gaps * (0.12 + 0.12 * noise(way * 6.0 + slow * 2.0)), inside);
		float second = cut(0.0, 0.035 - abs(inside - 0.42 - 0.12 * noise(way * 4.0 + 7.0))) * (1.0 - gaps * 0.6);
		float white = max(rim, second);
		col = mix(col, light_color, white);
		alpha = max(alpha, white * 0.95);
	} else {
		// A thin sheet of water: the floor shows through, deeper blots, slow
		// rings, and foam gathered at the edge.
		float deep = cut(0.5, fbm(at * 0.75 + off + slow * 0.4));
		col = mix(body_color, mix(body_color, deep_color, 0.42), deep);
		// Nearly solid: thin blue over orange sand turns purple.
		alpha = mix(0.93, 0.97, deep);
		// The sun is warm and would do the same, so the blue leans away from
		// it and matches the water in the air, which takes no light.
		col *= vec3(0.62, 1.06, 1.0);
		float ring_at = fract(r * 1.55 - slow * 1.6 + noise(way * 2.0 + off) * 0.5);
		float strokes = cut(0.56, noise(way * 2.8 + floor(r * 1.55 - slow * 1.6) * 5.0 + seed));
		float ring = cut(0.0, 0.055 - abs(ring_at - 0.5)) * strokes * cut(0.22, inside);
		float foam_width = 0.05 + 0.11 * noise(way * 5.0 + off + slow);
		float foam = shape * (1.0 - cut(foam_width, inside));
		float line = cut(foam_width, inside) * (1.0 - cut(foam_width + 0.05, inside));
		col = mix(col, deep_color, line * 0.55);
		float white = max(foam, ring);
		col = mix(col, light_color, white);
		alpha = max(alpha, white * 0.96);
	}
	// At the end the paint breaks into islands instead of fading out.
	float keep = 1.0 - cut(noise(at * 2.6 + off) * 0.75 + noise(at * 7.0 + off) * 0.25, worn);
	ALBEDO = col;
	ALPHA = alpha * shape * (worn > 0.0 ? keep : 1.0);
}

void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		float lit = smoothstep(0.42, 0.58, ATTENUATION);
		// Embers make their own light, so shadow barely touches them.
		vec3 shade = burning ? mix(shadow_tint, vec3(1.0), 0.75) : shadow_tint;
		DIFFUSE_LIGHT += mix(shade, vec3(1.0), lit);
	}
}
