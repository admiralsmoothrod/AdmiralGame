shader_type particles;

// Velocity-aligned particle shader (stretch + orient)
// Particles automatically face their direction of travel.
// Great for sparks, debris, trails, and muzzle flashes.

uniform vec4 head_color : source_color = vec4(1.0, 0.9, 0.5, 1.0);
uniform vec4 tail_color : source_color = vec4(0.8, 0.3, 0.1, 0.0);
uniform float min_stretch : hint_range(0.5, 2.0) = 1.0;
uniform float max_stretch : hint_range(1.0, 6.0) = 3.5;
uniform float speed_scale : hint_range(0.001, 0.05) = 0.012;

void process() {
	float life = COLOR.a;
	float speed = length(VELOCITY);
	
	// Color fade along the particle
	COLOR = mix(tail_color, head_color, life);
	COLOR.a *= life;
	
	if (speed > 2.0) {
		vec2 dir = normalize(VELOCITY);
		float stretch = mix(min_stretch, max_stretch, clamp(speed * speed_scale, 0.0, 1.0));
		
		// Align X-axis of the particle to velocity
		TRANSFORM[0] = vec2(dir.x, dir.y) * stretch * 6.0;
		// Perpendicular Y-axis for width
		TRANSFORM[1] = vec2(-dir.y, dir.x) * 3.0;
	}
	
	// Optional slight damping
	VELOCITY *= 1.0 - 0.6 * DELTA;
}
