shader_type particles;

// Simple bounce / ground collision approximation
// Particles bounce when they cross a horizontal line (useful for debris on water).

uniform float ground_y = 0.0;
uniform float bounce_damping : hint_range(0.1, 0.9) = 0.55;
uniform float gravity_strength = 180.0;
uniform vec4 debris_color : source_color = vec4(0.9, 0.5, 0.2, 1.0);

void start() {
	CUSTOM.z = 1.0; // bounce energy remaining
}

void process() {
	CUSTOM.w += DELTA / max(LIFETIME, 0.001);
	float life = clamp(1.0 - CUSTOM.w, 0.0, 1.0);
	
	// Gravity
	VELOCITY.y += gravity_strength * DELTA;
	
	// Simple ground bounce (assumes particles start above ground_y)
	if (TRANSFORM[3].y > ground_y && CUSTOM.z > 0.05) {
		TRANSFORM[3].y = ground_y;
		VELOCITY.y = -abs(VELOCITY.y) * bounce_damping * CUSTOM.z;
		CUSTOM.z *= 0.7; // lose energy each bounce
		VELOCITY.x *= 0.8;
	}
	
	// Drag
	VELOCITY.xy *= 1.0 - 0.8 * DELTA;
	
	COLOR = debris_color;
	COLOR.a *= life;
	
	// Squash on bounce (optional visual)
	float squash = 1.0 - abs(VELOCITY.y) * 0.002;
	TRANSFORM[1].y *= max(squash, 0.6);
	TRANSFORM[3].xy += VELOCITY.xy * DELTA;
}
