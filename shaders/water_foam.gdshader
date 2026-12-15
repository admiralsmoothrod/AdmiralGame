shader_type particles;

uniform vec4 water_color : source_color = vec4(0.55, 0.82, 1.0, 0.9);
uniform vec4 foam_color : source_color = vec4(0.95, 0.98, 1.0, 0.7);

void start() {
	float n = fract(sin(float(NUMBER) * 45.164) * 43758.5453);
	CUSTOM.x = n;
	CUSTOM.w = 0.0;
	float ang = n * 6.28318;
	VELOCITY = vec3(cos(ang) * (20.0 + n * 40.0), -30.0 - n * 50.0, 0.0);
}

void process() {
	CUSTOM.w += DELTA / max(LIFETIME, 0.001);
	float life = clamp(1.0 - CUSTOM.w, 0.0, 1.0);
	float foam_factor = smoothstep(0.25, 0.8, life);
	COLOR = mix(water_color, foam_color, foam_factor);
	COLOR.a *= life * life;
	VELOCITY.y += 50.0 * DELTA;
	VELOCITY.xy *= 1.0 - 1.6 * DELTA;
	TRANSFORM[3].xy += VELOCITY.xy * DELTA;
	float pulse = (1.0 + sin(TIME * 6.0 + CUSTOM.x * 15.0) * 0.08) * mix(1.3, 0.45, life);
	TRANSFORM[0].xy = vec2(pulse * 5.0, 0.0);
	TRANSFORM[1].xy = vec2(0.0, pulse * 5.0);
}
