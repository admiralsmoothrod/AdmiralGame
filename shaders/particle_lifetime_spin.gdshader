shader_type particles;

uniform float start_spin : hint_range(0.0, 30.0) = 12.0;
uniform float end_spin : hint_range(0.0, 10.0) = 0.5;
uniform vec4 color_start : source_color = vec4(1.0, 0.9, 0.4, 1.0);
uniform vec4 color_end : source_color = vec4(0.4, 0.2, 0.1, 0.0);

void start() {
	float n = fract(sin(float(NUMBER) * 12.9898) * 43758.5453);
	float m = fract(sin(float(NUMBER) * 91.17) * 23421.631);
	CUSTOM.x = n * 2.0 - 1.0;
	CUSTOM.y = m;
	CUSTOM.w = 0.0;
}

void process() {
	CUSTOM.w += DELTA / max(LIFETIME, 0.001);
	float life = clamp(1.0 - CUSTOM.w, 0.0, 1.0);
	COLOR = mix(color_end, color_start, life);
	COLOR.a *= life;
	TRANSFORM[3].xy += VELOCITY.xy * DELTA;
	float spin = mix(end_spin, start_spin, life);
	float angle = CUSTOM.y * 6.28318 + TIME * spin * CUSTOM.x;
	float c = cos(angle);
	float s = sin(angle);
	TRANSFORM[0].xy = vec2(c, s) * 4.0;
	TRANSFORM[1].xy = vec2(-s, c) * 4.0;
	VELOCITY.xy *= 1.0 - 1.2 * DELTA;
}
