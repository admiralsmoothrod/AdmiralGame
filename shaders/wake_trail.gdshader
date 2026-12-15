shader_type particles;

uniform vec4 foam_color : source_color = vec4(0.95, 0.98, 1.0, 0.75);
uniform vec4 water_color : source_color = vec4(0.45, 0.68, 0.85, 0.0);
uniform float wave_speed = 2.4;

void start() {
	float n = fract(sin(float(NUMBER) * 78.233) * 43758.5453);
	CUSTOM.x = n * 2.0 - 1.0;
	CUSTOM.w = 0.0;
	VELOCITY = vec3(CUSTOM.x * 10.0, 8.0 + n * 18.0, 0.0);
}

void process() {
	CUSTOM.w += DELTA / max(LIFETIME, 0.001);
	float life = clamp(1.0 - CUSTOM.w, 0.0, 1.0);
	float foam = smoothstep(0.15, 0.75, life);
	COLOR = mix(water_color, foam_color, foam);
	COLOR.a *= pow(max(life, 0.001), 1.15);
	VELOCITY.x += sin(TIME * wave_speed + CUSTOM.x * 6.0) * 6.0 * DELTA;
	VELOCITY.xy *= 1.0 - 0.7 * DELTA;
	TRANSFORM[3].xy += VELOCITY.xy * DELTA;
	float expand = mix(1.15, 0.4, life);
	TRANSFORM[0].xy = vec2(expand * 3.2, 0.0);
	TRANSFORM[1].xy = vec2(0.0, expand * 2.2);
}
