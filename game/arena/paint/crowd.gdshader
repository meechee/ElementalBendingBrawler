shader_type spatial;
render_mode ambient_light_disabled, specular_disabled, cull_disabled;
// People in the stands: painted cut-outs that turn to the camera, two
// triangles each, all in one draw. crowd.webp holds shares of paint (R skin,
// G robe, B trim, the rest hair and ink), so sixteen drawings become a crowd.
// They shift about on the drawing clock and jump up when the fight gives them
// a reason. INSTANCE_CUSTOM: drawing, colours, spirit, how much light it gets.

#include "shade.gdshaderinc"
#include "opening.gdshaderinc"

uniform sampler2D people : repeat_disable, filter_linear_mipmap_anisotropic;
// 0 a quiet round, 1 a knockout. Set by the game.
uniform float cheer = 0.0;
uniform float moving = 1.0;
uniform vec3 ink : source_color = vec3(0.085, 0.070, 0.070);
uniform float haze_most = 0.05;

const vec3 ROBES[10] = {vec3(0.330, 0.390, 0.300), vec3(0.255, 0.300, 0.290), vec3(0.430, 0.170, 0.145), vec3(0.520, 0.460, 0.350), vec3(0.340, 0.255, 0.225),
	vec3(0.215, 0.235, 0.265), vec3(0.430, 0.340, 0.230), vec3(0.520, 0.455, 0.350), vec3(0.330, 0.205, 0.215), vec3(0.290, 0.345, 0.245)};
const vec3 TRIMS[5] = {vec3(0.600, 0.510, 0.350), vec3(0.200, 0.185, 0.175), vec3(0.450, 0.200, 0.150), vec3(0.560, 0.545, 0.470), vec3(0.250, 0.330, 0.300)};
const vec3 SKINS[4] = {vec3(0.740, 0.540, 0.390), vec3(0.670, 0.465, 0.325), vec3(0.550, 0.365, 0.255), vec3(0.780, 0.595, 0.440)};

varying flat vec3 robe;
varying flat vec3 trim;
varying flat vec3 skin;
varying flat float lit;
varying float foot;

vec3 linear(vec3 c) {
	return c * (c * (c * 0.305306 + 0.682171) + 0.012523);
}

void vertex() {
	float t = DRAWING / 12.0 * moving;
	vec4 who = INSTANCE_CUSTOM;
	float spirit = clamp(cheer * 1.4 - who.z * 0.45 * step(cheer, 0.95), 0.0, 1.0);
	// A few people never settle down, even in a quiet round.
	float restless = step(0.94, who.z) * step(0.35, sin(t * 0.6 + who.x * 40.0));
	float up = step(0.42, max(spirit, restless));
	float drawing = floor(who.x * 15.99);
	vec2 cell = vec2(mod(drawing, 8.0), floor(drawing / 8.0) + up * 2.0);
	UV = (cell + UV) / vec2(8.0, 4.0);
	robe = linear(ROBES[int(who.y * 9.99)]);
	trim = linear(TRIMS[int(fract(who.y * 37.0) * 4.99)]);
	skin = linear(SKINS[int(fract(who.y * 91.0) * 3.99)]);
	lit = who.w;
	foot = VERTEX.y;

	float beat = who.x * 20.0 + who.y * 31.0;
	float hop = abs(sin(t * 5.5 + beat)) * 0.15 * up;
	float lean = sin(t * 1.3 + beat) * 0.030 + sin(t * 6.0 + beat) * 0.05 * up;
	vec3 at = MODEL_MATRIX[3].xyz;
	// Whoever would sit in the way of a camera in the stands is left out.
	float opened = opening(at + vec3(0.0, 0.6, 0.0), CAMERA_POSITION_WORLD);
	float size = length(MODEL_MATRIX[1].xyz) * step(opened, -1.6);
	lit *= 1.0 - behind(opened - 1.0, at) * 0.8;
	vec2 eye = normalize(CAMERA_POSITION_WORLD.xz - at.xz + vec2(0.0001, 0.0));
	vec3 right = vec3(eye.y, 0.0, -eye.x);
	float x = VERTEX.x * (who.z > 0.5 ? 1.0 : -1.0) + lean * VERTEX.y;
	VERTEX = at + (right * x * 0.8 + vec3(0.0, VERTEX.y + hop, 0.0)) * size;
	MODELVIEW_MATRIX = VIEW_MATRIX;
}

void fragment() {
	vec4 t = texture(people, UV);
	float rest = clamp(1.0 - t.r - t.g - t.b, 0.0, 1.0);
	vec3 col = skin * t.r + robe * t.g + trim * t.b + ink * rest * 0.5;
	// Legs sink into the shade of the row in front.
	col *= mix(0.45, 1.0, smoothstep(0.02, 0.50, foot)) * lit;
	// In shade the colours close up, and all of them lean to the warm of the
	// stone round them.
	col = mix(vec3(dot(col, vec3(0.30, 0.59, 0.11))) * vec3(1.08, 1.0, 0.84), col, 0.72) * vec3(1.16, 1.04, 0.74);
	float far = clamp((length(VERTEX) - 14.0) / 56.0, 0.0, 1.0);
	ALBEDO = mix(col, HAZE_COLOR * HAZE_COLOR, far * haze_most);
	ALPHA = t.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
}

void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		DIFFUSE_LIGHT += vec3(1.0);
	} else {
		DIFFUSE_LIGHT += LIGHT_COLOR * smoothstep(0.0, 0.6, ATTENUATION) * 0.08;
	}
}
