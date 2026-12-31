shader_type spatial;
render_mode ambient_light_disabled, specular_disabled;
// The cistern floor as a painted backdrop: rings of sun-bleached paving laid
// in staggered courses, each stone its own tone, joints drawn with a dark
// line and a pale lip, and broad brushwork over all of it. No outlines and
// middle values only, so the fighters own every hard edge and every dark.

uniform vec3 stone_light : source_color = vec3(0.945, 0.859, 0.682);
uniform vec3 stone_mid : source_color = vec3(0.890, 0.792, 0.616);
uniform vec3 stone_dark : source_color = vec3(0.824, 0.718, 0.557);
uniform vec3 joint_color : source_color = vec3(0.639, 0.525, 0.416);
uniform vec3 lip_color : source_color = vec3(0.984, 0.925, 0.784);
uniform vec3 damp_color : source_color = vec3(0.788, 0.690, 0.557);
uniform vec3 moss_color : source_color = vec3(0.663, 0.659, 0.416);
uniform vec3 water_color : source_color = vec3(0.373, 0.624, 0.733);
uniform vec3 water_light : source_color = vec3(0.706, 0.859, 0.875);
uniform vec3 shadow_tint : source_color = vec3(0.616, 0.561, 0.624);
// Width of one ring of paving, and the length of a stone along it.
uniform float course = 1.05;
uniform float stone_length = 1.75;
// Where the water channel runs, from the centre. 0 = no channel.
uniform float channel_radius = 16.0;
uniform float channel_width = 1.0;
uniform float sun_graze = 0.25;
// The 12-a-second clock, set from the game so the water steps like a drawing.
uniform float drawing = 0.0;

varying vec3 world_pos;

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
}

void fragment() {
	vec2 p = world_pos.xz;
	// A hand does not rule its lines: everything is measured from a place
	// that has been pushed about a little.
	vec2 q = p + (vec2(fbm(p * 0.9), fbm(p * 0.9 + 40.0)) - 0.5) * 0.16;
	float r = length(q);
	float ang = atan(q.y, q.x);
	float ring = floor(r / course);
	float in_ring = fract(r / course);
	// Stones per ring grow with the ring, and every other ring is shifted.
	float count = max(6.0, floor(TAU * (ring + 0.5) * course / stone_length));
	float along = ang / TAU * count + hash(vec2(ring, 3.0));
	float stone = floor(along);
	float in_stone = fract(along);
	float arc = TAU * (ring + 0.5) * course / count;
	float id = hash(vec2(ring * 7.0 + 1.0, mod(stone, count)));
	// The centre is one round slab.
	if (ring < 1.0) {
		id = 0.4;
		in_stone = 0.5;
	}

	// Brushwork: two sizes of soft blotches, pushed towards three tones.
	float broad = fbm(p * 0.22 + id * 9.0);
	float fine = fbm(p * 1.7 + id * 31.0);
	float tone = id * 0.55 + broad * 0.6 + fine * 0.25 - 0.2;
	vec3 col = mix(stone_dark, stone_mid, smoothstep(0.30, 0.42, tone));
	col = mix(col, stone_light, smoothstep(0.56, 0.68, tone));
	// Dry strokes dragged along each stone.
	float drag = noise(vec2(along * 9.0 + id * 50.0, r * 1.3));
	col = mix(col, stone_light, smoothstep(0.72, 0.9, drag) * 0.35);
	// Old damp from when this was a cistern: wide soft stains.
	float damp = smoothstep(0.52, 0.66, fbm(p * 0.11 + 7.0)) * 0.5;
	col = mix(col, damp_color, damp * 0.45);

	// Joints: a dark line where two stones meet and a pale lip beside it on
	// the side the sun reaches.
	float edge_r = min(in_ring, 1.0 - in_ring) * course;
	float edge_a = min(in_stone, 1.0 - in_stone) * arc;
	float edge = ring < 1.0 ? (1.0 - in_ring) * course : min(edge_r, edge_a);
	float wob = (noise(p * 5.0) - 0.5) * 0.012;
	float joint = 1.0 - smoothstep(0.012, 0.026, edge + wob);
	float lip = (1.0 - smoothstep(0.03, 0.075, edge + wob)) * (1.0 - joint);
	float lit_side = step(0.5, in_ring) * 0.6 + step(0.5, in_stone) * 0.4;
	col = mix(col, lip_color, lip * 0.55 * lit_side);
	col = mix(col, stone_dark, lip * 0.35 * (1.0 - lit_side));
	// Grit and a little moss live in some joints, not all.
	float broken = smoothstep(0.25, 0.5, noise(p * 0.7 + 3.0));
	col = mix(col, joint_color, joint * (0.45 + 0.4 * broken));
	float moss = joint * smoothstep(0.62, 0.74, noise(p * 0.45 + 90.0));
	col = mix(col, moss_color, moss * 0.8);
	// Chips knocked out of a few corners.
	float chip = smoothstep(0.80, 0.86, noise(p * 2.6 + id * 77.0)) * (1.0 - smoothstep(0.05, 0.22, edge));
	col = mix(col, joint_color, chip * 0.55);

	// The water channel: flat colour with a few pale shapes that change on
	// the drawing clock, held in by a kerb.
	if (channel_radius > 0.0) {
		float d = abs(length(p) - channel_radius);
		float half_w = channel_width * 0.5;
		float water = 1.0 - smoothstep(half_w - 0.02, half_w + 0.02, d);
		float kerb = (1.0 - smoothstep(half_w + 0.10, half_w + 0.14, d)) * (1.0 - water);
		col = mix(col, lip_color, kerb * 0.6);
		float flow = fbm(vec2(atan(p.y, p.x) * channel_radius * 0.9 + floor(drawing / 2.0) * 0.37, length(p) * 2.2));
		vec3 wcol = mix(water_color, water_light, step(0.6, flow));
		wcol = mix(wcol, water_color * 0.82, smoothstep(half_w * 0.55, half_w, d));
		col = mix(col, wcol, water);
	}
	ALBEDO = col;
}

void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		float lit = smoothstep(0.42, 0.58, ATTENUATION)
			* smoothstep(sun_graze - 0.01, sun_graze + 0.01, dot(NORMAL, LIGHT));
		DIFFUSE_LIGHT += mix(shadow_tint, vec3(1.0), lit);
	} else {
		float glow = smoothstep(0.02, 0.06, ATTENUATION) + smoothstep(0.2, 0.26, ATTENUATION);
		DIFFUSE_LIGHT += LIGHT_COLOR * glow * 0.012;
	}
}
