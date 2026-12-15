shader_type particles;

uniform vec4 color_start : source_color = vec4(1.0, 0.8, 0.3, 1.0);
uniform vec4 color_end : source_color = vec4(0.4, 0.2, 0.1, 0.0);
uniform float stretch_factor : hint_range(0.0, 4.0) = 1.5;

void start() {
	CUSTOM.w = 0.0;
	float n = fract(sin(float(NUMBER) * 19.19) * 43758.5453);
	VELOCITY = vec3((n - 0.5) * 40.0, -20.0 - n * 30.0, 0.0);
}

void process() {
	CUSTOM.w += DELTA / max(LIFETIME, 0.001);
	float life = clamp(1.0 - CUSTOM.w, 0.0, 1.0);
	COLOR = mix(color_end, color_start, life);
	COLOR.a *= life;
	TRANSFORM[3].xy += VELOCITY.xy * DELTA;
	float speed = length(VELOCITY.xy);
	vec2 dir = vec2(0.0, -1.0);
	if (speed > 1.0) {
		dir = VELOCITY.xy / speed;
	}
	float stretch = 1.0 + speed * 0.01 * stretch_factor;
	TRANSFORM[0].xy = mix(vec2(1.0, 0.0), dir, 0.7) * stretch * 4.0;
	TRANSFORM[1].xy = vec2(-dir.y, dir.x) * 3.0;
	VELOCITY.xy *= 1.0 - 0.8 * DELTA;
}
