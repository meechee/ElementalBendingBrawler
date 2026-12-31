shader_type spatial;
render_mode ambient_light_disabled, specular_disabled;
// People in the stands: flat shapes in the wall's own colours, never details.
// They shift about on the drawing clock and throw their arms up when the
// fight gives them a reason. INSTANCE_CUSTOM: phase, tone, spirit, scale.

#include "shade.gdshaderinc"

uniform vec3 low : source_color = vec3(0.365, 0.290, 0.275);
uniform vec3 high : source_color = vec3(0.560, 0.435, 0.355);
// 0 a quiet round, 1 a knockout. Set by the game.
uniform float cheer = 0.0;
uniform float moving = 1.0;

varying vec2 look;

void vertex() {
	float t = DRAWING / 12.0 * moving;
	vec4 who = INSTANCE_CUSTOM;
	look = vec2(who.y, COLOR.r);
	float spirit = clamp(cheer * 1.4 - who.z * 0.4 * step(cheer, 0.95), 0.0, 1.0);
	// A few people never settle down, even in a quiet round.
	float restless = step(0.90, who.z) * smoothstep(0.2, 0.9, sin(t * 0.6 + who.x * 40.0));
	float up = max(spirit, restless);
	if (COLOR.g > 0.5) {
		vec3 shoulder = vec3(sign(VERTEX.x) * 0.24, 1.30, 0.0);
		vec3 arm = VERTEX - shoulder;
		float a = up * (2.45 + 0.35 * sin(t * 9.0 + who.x * 30.0)) * sign(shoulder.x);
		arm.xy = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * arm.xy;
		VERTEX = shoulder + arm;
	}
	float hop = abs(sin(t * 5.5 + who.x * 20.0)) * 0.16 * up;
	float idle = sin(t * 1.4 + who.x * 25.0) * 0.025;
	VERTEX.y += hop;
	VERTEX.x += idle * VERTEX.y * 1.3;
}

void fragment() {
	vec3 col = mix(low, high, clamp(look.x * 0.8 + (look.y - 0.4) * 0.35, 0.0, 1.0));
	float far = clamp((length(VERTEX) - 14.0) / 56.0, 0.0, 1.0);
	ALBEDO = mix(col, HAZE_COLOR * HAZE_COLOR, far * 0.30);
}

void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		DIFFUSE_LIGHT += mix(vec3(0.70, 0.62, 0.60), vec3(1.0), smoothstep(0.42, 0.58, ATTENUATION));
	}
}
