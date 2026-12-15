shader_type particles;

// GPU-based continuous particle rotation
// Particles spin at a controllable speed, independent of velocity.

uniform float spin_speed : hint_range(-20.0, 20.0) = 6.0;
uniform float spin_variation : hint_range(0.0, 10.0) = 3.0;
uniform vec4 particle_color : source_color = vec4(1.0, 0.7, 0.3, 1.0);

void start() {
	// Store a unique spin offset per particle in CUSTOM
	CUSTOM.x = randf_range(-1.0, 1.0);
}

void process() {
	float life = COLOR.a;
	COLOR = particle_color;
	COLOR.a *= life;
	
	// Continuous rotation
	float angle = (TIME * spin_speed + CUSTOM.x * spin_variation) * life;
	float c = cos(angle);
	float s = sin(angle);
	
	// Apply 2D rotation to the particle transform
	mat2 rot = mat2(vec2(c, -s), vec2(s, c));
	TRANSFORM[0] = rot * TRANSFORM[0];
	TRANSFORM[1] = rot * TRANSFORM[1];
}
