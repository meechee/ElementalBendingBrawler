shader_type spatial;
render_mode ambient_light_disabled, specular_disabled;
// Painted backdrop surface: soft mottled brushwork from layered noise, no
// outline, lower contrast than the fighters. Cast shadows fall on it with a
// hard edge and one warm-grey tint, the same one the arena's own shaders use
// (SHADE_TINT in game/arena/paint/shade.gdshaderinc; a test keeps them equal).

uniform vec3 color_a : source_color = vec3(0.86, 0.80, 0.68);
uniform vec3 color_b : source_color = vec3(0.74, 0.69, 0.60);
uniform vec3 shadow_tint : source_color = vec3(0.620, 0.565, 0.620);
uniform float scale = 0.35;
uniform float streak = 1.0;
// A face the sun only grazes is painted as shade. See toon.gdshader.
uniform float sun_graze = 0.3;
// Floor markings: rings and six wedge joints, drawn only when floor_radius > 0.
uniform float floor_radius = 0.0;
uniform vec3 joint_color : source_color = vec3(0.60, 0.56, 0.50);
uniform vec3 channel_color : source_color = vec3(0.35, 0.68, 0.70);

varying vec3 world_pos;
varying vec3 world_normal;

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

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec2 uv = abs(world_normal.y) > 0.5 ? world_pos.xz : vec2(atan(world_pos.z, world_pos.x) * 12.0, world_pos.y * streak);
	float n = fbm(uv * scale);
	float broad = fbm(uv * scale * 0.23 + 31.0);
	// Posterise softly so it reads as brush strokes, not as a gradient.
	float t = smoothstep(0.35, 0.65, n) * 0.6 + smoothstep(0.4, 0.6, broad) * 0.4;
	vec3 col = mix(color_b, color_a, t);
	if (floor_radius > 0.0) {
		float r = length(world_pos.xz);
		float wobble = (noise(world_pos.xz * 0.8) - 0.5) * 0.12;
		float ring = 1.0 - smoothstep(0.04, 0.09, abs(mod(r + wobble, 3.0) - 1.5));
		float ang = atan(world_pos.z, world_pos.x) + PI / 6.0;
		float wedge = abs(mod(ang, PI / 3.0) - PI / 6.0) * r;
		float joint = (1.0 - smoothstep(0.04, 0.09, wedge + wobble * 0.3)) * step(2.5, r);
		col = mix(col, joint_color, max(ring, joint) * 0.55);
		float channel = smoothstep(floor_radius - 2.3, floor_radius - 2.15, r) * (1.0 - smoothstep(floor_radius - 1.25, floor_radius - 1.1, r));
		vec3 water = mix(channel_color, channel_color * 1.18, step(0.55, fbm(world_pos.xz * 0.9 + vec2(TIME * 0.15, 0.0))));
		col = mix(col, water, channel);
	}
	ALBEDO = col;
}

void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		float lit = smoothstep(0.42, 0.58, ATTENUATION)
			* smoothstep(sun_graze - 0.01, sun_graze + 0.01, dot(NORMAL, LIGHT));
		DIFFUSE_LIGHT += mix(shadow_tint, vec3(1.0), lit);
	} else {
		// Two soft-edged bands of warm light around a flame, kept faint so the
		// backdrop stays in its middle values.
		float glow = smoothstep(0.02, 0.06, ATTENUATION) + smoothstep(0.2, 0.26, ATTENUATION);
		DIFFUSE_LIGHT += LIGHT_COLOR * glow * 0.012;
	}
}
