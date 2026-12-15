shader_type particles;

// Lifetime-driven rotation (spins fast at birth, slows as it dies)
// Useful for explosions and impact debris.

uniform float start_spin : hint_range(0.0, 30.0) = 12.0;
uniform float end_spin : hint_range(0.0, 10.0) = 0.5;
uniform vec4 color_start : source_color = vec4(1.0, 0.9, 0.4, 1.0);
uniform vec4 color_end : source_color = vec4(0.4, 0.2, 0.1, 0.0);

void start() {
	CUSTOM.x = randf_range(-1.0, 1.0); // direction
	CUSTOM.y = randf();                // phase offset
}

void process() {
	float life = COLOR.a;
	
	COLOR = mix(color_end, color_start, life);
	COLOR.a *= life;
	
	// Spin slows down over lifetime
	float spin = mix(end_spin, start_spin, life);
	float angle = CUSTOM.y * 6.28 + TIME * spin * CUSTOM.x;
	
	float c = cos(angle);
	float s = sin(angle);
	mat2 rot = mat2(vec2(c, -s), vec2(s, c));
	
	TRANSFORM[0] = rot * vec2(4.0, 0.0);
	TRANSFORM[1] = rot * vec2(0.0, 4.0);
	
	// Gentle slowdown
	VELOCITY *= 1.0 - 1.2 * DELTA;
}
