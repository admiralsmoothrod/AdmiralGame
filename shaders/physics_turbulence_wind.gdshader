shader_type particles;

// Turbulence + wind physics
// Useful for smoke, embers, and floating debris affected by wind.

uniform vec2 wind = vec2(30.0, -10.0);
uniform float turbulence_strength : hint_range(0.0, 80.0) = 25.0;
uniform float turbulence_scale : hint_range(0.1, 5.0) = 1.5;
uniform vec4 smoke_color : source_color = vec4(0.4, 0.35, 0.3, 0.6);

void process() {
	CUSTOM.w += DELTA / max(LIFETIME, 0.001);
	float life = clamp(1.0 - CUSTOM.w, 0.0, 1.0);
	
	// Constant wind
	VELOCITY.xy += wind * DELTA;
	
	// Simple procedural turbulence
	float t = TIME * 2.0;
	vec2 turb = vec2(
		sin(TRANSFORM[3].x * turbulence_scale + t + CUSTOM.x * 10.0),
		cos(TRANSFORM[3].y * turbulence_scale + t * 0.7 + CUSTOM.y * 8.0)
	);
	VELOCITY.xy += turb * turbulence_strength * DELTA;
	
	// Light damping
	VELOCITY.xy *= 1.0 - 0.4 * DELTA;
	
	COLOR = smoke_color;
	COLOR.a *= life * life;
	
	// Expand over time
	float expand = 1.0 + (1.0 - life) * 1.5;
	TRANSFORM[0] *= expand;
	TRANSFORM[1] *= expand;
	TRANSFORM[3].xy += VELOCITY.xy * DELTA;
}
