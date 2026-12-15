shader_type particles;

// Velocity-based tumbling rotation
// Particles rotate faster when moving quickly (debris / sparks feel).

uniform float tumble_strength : hint_range(0.0, 15.0) = 4.0;
uniform float base_spin : hint_range(-10.0, 10.0) = 1.5;
uniform vec4 hot_color : source_color = vec4(1.0, 0.8, 0.3, 1.0);
uniform vec4 cool_color : source_color = vec4(0.6, 0.3, 0.15, 0.0);

void start() {
	CUSTOM.x = randf_range(0.0, 6.28); // random initial angle
	CUSTOM.y = randf_range(-1.0, 1.0); // spin direction
}

void process() {
	float life = COLOR.a;
	float speed = length(VELOCITY);
	
	COLOR = mix(cool_color, hot_color, life);
	COLOR.a *= life;
	
	// Rotation speed scales with velocity
	float angle = CUSTOM.x + TIME * (base_spin + speed * 0.05 * tumble_strength) * CUSTOM.y;
	float c = cos(angle);
	float s = sin(angle);
	
	mat2 rot = mat2(vec2(c, -s), vec2(s, c));
	
	// Keep some stretch from velocity while rotating
	vec2 dir = speed > 1.0 ? normalize(VELOCITY) : vec2(1.0, 0.0);
	float stretch = 1.0 + speed * 0.008;
	TRANSFORM[0] = rot * (dir * stretch * 5.0);
	TRANSFORM[1] = rot * (vec2(-dir.y, dir.x) * 3.0);
}
