shader_type spatial;
render_mode ambient_light_disabled, specular_disabled, cull_disabled;
// The cistern wall as a painted backdrop: big dressed blocks in staggered
// courses, pale where the sun has bleached them and stained in bands where
// the water once stood. Soft edges, middle values, no outline.

uniform vec3 block_light : source_color = vec3(0.910, 0.812, 0.624);
uniform vec3 block_mid : source_color = vec3(0.855, 0.753, 0.573);
uniform vec3 block_dark : source_color = vec3(0.784, 0.671, 0.502);
uniform vec3 joint_color : source_color = vec3(0.659, 0.541, 0.400);
uniform vec3 lip_color : source_color = vec3(0.961, 0.886, 0.722);
uniform vec3 stain_color : source_color = vec3(0.718, 0.635, 0.494);
uniform vec3 moss_color : source_color = vec3(0.635, 0.627, 0.404);
uniform vec3 shadow_tint : source_color = vec3(0.667, 0.616, 0.678);
uniform float course = 0.52;
uniform float block_length = 1.35;
uniform float wall_radius = 18.0;
uniform float wall_height = 2.6;
// Heights the water once stood at.
uniform float tide_low = 0.55;
uniform float tide_high = 1.25;
uniform float sun_graze = 0.12;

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
	// Unrolled: metres round the wall, metres up it.
	vec2 uv = vec2(atan(world_pos.z, world_pos.x) * wall_radius, world_pos.y);
	if (abs(world_normal.y) > 0.5) {
		uv = world_pos.xz;
	}
	vec2 q = uv + (vec2(fbm(uv * 0.8), fbm(uv * 0.8 + 40.0)) - 0.5) * 0.14;
	float row = floor(q.y / course);
	float in_row = fract(q.y / course);
	float along = q.x / block_length + hash(vec2(row, 5.0));
	float block = floor(along);
	float in_block = fract(along);
	float id = hash(vec2(block, row * 3.0 + 2.0));

	float broad = fbm(uv * 0.25 + id * 9.0);
	float fine = fbm(uv * 1.9 + id * 31.0);
	float tone = id * 0.5 + broad * 0.6 + fine * 0.22 - 0.16;
	vec3 col = mix(block_dark, block_mid, smoothstep(0.30, 0.42, tone));
	col = mix(col, block_light, smoothstep(0.56, 0.68, tone));
	// Brush dragged along the courses.
	float drag = noise(vec2(q.x * 0.9, q.y * 7.0 + id * 20.0));
	col = mix(col, block_light, smoothstep(0.7, 0.9, drag) * 0.3);

	// Tide marks: two ragged bands, darkest just under each line, and runs
	// that have dripped from them.
	float ragged = (fbm(vec2(uv.x * 0.6, 3.0)) - 0.5) * 0.5;
	float low = 1.0 - smoothstep(tide_low + ragged - 0.05, tide_low + ragged + 0.05, uv.y);
	float high = 1.0 - smoothstep(tide_high + ragged * 1.3 - 0.06, tide_high + ragged * 1.3 + 0.06, uv.y);
	float drip = smoothstep(0.62, 0.8, noise(vec2(uv.x * 2.4, 11.0))) * smoothstep(0.0, 1.0, noise(vec2(uv.x * 2.4 + 9.0, uv.y * 0.7)));
	float stain = low * 0.55 + high * 0.28 + drip * high * 0.25;
	col = mix(col, stain_color, clamp(stain, 0.0, 0.75));
	// Bleached towards the top, where the sun has had it longest.
	col = mix(col, block_light, smoothstep(wall_height * 0.55, wall_height, uv.y) * 0.3);

	// Joints with a pale lip under each one.
	float edge = min(min(in_row, 1.0 - in_row) * course, min(in_block, 1.0 - in_block) * block_length);
	float wob = (noise(uv * 5.0) - 0.5) * 0.012;
	float joint = 1.0 - smoothstep(0.014, 0.03, edge + wob);
	float lip = (1.0 - smoothstep(0.035, 0.085, edge + wob)) * (1.0 - joint);
	float top_side = step(0.5, in_row);
	col = mix(col, lip_color, lip * 0.5 * top_side);
	col = mix(col, block_dark, lip * 0.35 * (1.0 - top_side));
	col = mix(col, joint_color, joint * 0.65);
	// Moss in the joints below the low tide mark.
	float moss = joint * low * smoothstep(0.5, 0.64, noise(uv * 0.6 + 50.0));
	col = mix(col, moss_color, moss * 0.85);
	// A dark foot where the wall meets the floor.
	col = mix(col, joint_color, (1.0 - smoothstep(0.0, 0.22, uv.y)) * 0.4 * step(abs(world_normal.y), 0.5));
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
