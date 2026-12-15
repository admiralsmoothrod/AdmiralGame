shader_type particles;

uniform vec4 head_color : source_color = vec4(1.0, 0.92, 0.5, 1.0);
uniform vec4 tail_color : source_color = vec4(0.55, 0.2, 0.05, 0.0);
uniform float stretch_amount : hint_range(0.5, 4.0) = 1.8;
uniform float fade_power : hint_range(0.5, 3.0) = 1.4;

void start() {
	float n = fract(sin(float(NUMBER) * 12.9898) * 43758.5453);
	CUSTOM.w = 0.0;
	VELOCITY = vec3((n - 0.5) * 14.0, 16.0 + n * 22.0, 0.0);
}

void process() {
	CUSTOM.w += DELTA / max(LIFETIME, 0.001);
	float life = clamp(1.0 - CUSTOM.w, 0.0, 1.0);
	COLOR = mix(tail_color, head_color, pow(max(life, 0.001), fade_power));
	COLOR.a *= life;
	TRANSFORM[3].xy += VELOCITY.xy * DELTA;
	vec2 vel = VELOCITY.xy;
	float speed = length(vel);
	if (speed > 1.0) {
		vec2 dir = vel / speed;
		float stretch = 1.0 + speed * 0.01 * stretch_amount;
		TRANSFORM[0].xy = dir * stretch * 5.0;
		TRANSFORM[1].xy = vec2(-dir.y, dir.x) * 2.2;
	}
	VELOCITY.xy *= 1.0 - 1.4 * DELTA;
}
