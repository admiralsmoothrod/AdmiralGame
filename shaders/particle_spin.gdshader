shader_type particles;

uniform float spin_speed : hint_range(-20.0, 20.0) = 6.0;
uniform float spin_variation : hint_range(0.0, 10.0) = 3.0;
uniform vec4 particle_color : source_color = vec4(1.0, 0.7, 0.3, 1.0);

void start() {
	float n = fract(sin(float(NUMBER) * 12.9898 + float(RANDOM_SEED) * 0.001) * 43758.5453);
	CUSTOM.x = n * 2.0 - 1.0;
	CUSTOM.w = 0.0;
}

void process() {
	CUSTOM.w += DELTA / max(LIFETIME, 0.001);
	float life = clamp(1.0 - CUSTOM.w, 0.0, 1.0);
	COLOR = particle_color;
	COLOR.a *= life;
	TRANSFORM[3].xy += VELOCITY.xy * DELTA;
	float angle = TIME * spin_speed + CUSTOM.x * spin_variation;
	float c = cos(angle);
	float s = sin(angle);
	float size = mix(2.0, 5.0, life);
	TRANSFORM[0].xy = vec2(c, s) * size;
	TRANSFORM[1].xy = vec2(-s, c) * size;
}
