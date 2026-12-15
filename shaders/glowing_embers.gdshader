shader_type particles;

uniform float glow_intensity : hint_range(0.0, 5.0) = 2.2;
uniform vec4 hot_color : source_color = vec4(1.0, 0.82, 0.28, 1.0);
uniform vec4 cool_color : source_color = vec4(0.55, 0.12, 0.04, 0.0);
uniform float flicker_speed = 8.0;

void start() {
	float n = fract(sin(float(NUMBER) * 12.9898) * 43758.5453);
	float m = fract(sin(float(NUMBER) * 78.233) * 24634.6345);
	CUSTOM.x = n;
	CUSTOM.y = m;
	CUSTOM.w = 0.0;
	float ang = n * 6.28318;
	VELOCITY = vec3(cos(ang), sin(ang), 0.0) * (40.0 + m * 90.0);
}

void process() {
	CUSTOM.w += DELTA / max(LIFETIME, 0.001);
	float life = clamp(1.0 - CUSTOM.w, 0.0, 1.0);
	float flicker = 0.75 + 0.25 * sin(TIME * flicker_speed + CUSTOM.x * 20.0);
	COLOR = mix(cool_color, hot_color, life * flicker);
	COLOR.rgb *= glow_intensity * life;
	COLOR.a *= life;
	VELOCITY.y -= 12.0 * DELTA;
	VELOCITY.x += sin(TIME * 5.0 + CUSTOM.y * 10.0) * 8.0 * DELTA;
	TRANSFORM[3].xy += VELOCITY.xy * DELTA;
	float s = mix(0.4, 1.6, life);
	TRANSFORM[0].xy = vec2(s * 3.0, 0.0);
	TRANSFORM[1].xy = vec2(0.0, s * 3.0);
}
