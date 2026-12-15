shader_type particles;

uniform vec4 head_color : source_color = vec4(1.0, 0.9, 0.5, 1.0);
uniform vec4 tail_color : source_color = vec4(0.8, 0.3, 0.1, 0.0);
uniform float min_stretch : hint_range(0.5, 2.0) = 1.0;
uniform float max_stretch : hint_range(1.0, 6.0) = 3.5;
uniform float speed_scale : hint_range(0.001, 0.05) = 0.012;

void start() {
	CUSTOM.w = 0.0;
	float n = fract(sin(float(NUMBER) * 12.9898) * 43758.5453);
	float ang = n * 6.28318;
	VELOCITY = vec3(cos(ang), sin(ang), 0.0) * (30.0 + n * 50.0);
}

void process() {
	CUSTOM.w += DELTA / max(LIFETIME, 0.001);
	float life = clamp(1.0 - CUSTOM.w, 0.0, 1.0);
	float speed = length(VELOCITY.xy);
	COLOR = mix(tail_color, head_color, life);
	COLOR.a *= life;
	TRANSFORM[3].xy += VELOCITY.xy * DELTA;
	if (speed > 2.0) {
		vec2 dir = VELOCITY.xy / speed;
		float stretch = mix(min_stretch, max_stretch, clamp(speed * speed_scale, 0.0, 1.0));
		TRANSFORM[0].xy = dir * stretch * 6.0;
		TRANSFORM[1].xy = vec2(-dir.y, dir.x) * 3.0;
	}
	VELOCITY.xy *= 1.0 - 0.6 * DELTA;
}
