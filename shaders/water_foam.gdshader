shader_type particles;

// Stylized water splash / foam particle shader
// Soft edges, foam-like fading, slight upward pop

uniform vec4 water_color : source_color = vec4(0.7, 0.9, 1.0, 0.85);
uniform vec4 foam_color : source_color = vec4(1.0, 1.0, 1.0, 0.6);
uniform float softness = 1.5;

void process() {
	float life = COLOR.a;
	
	// Mix water to foam based on velocity and life
	float foam_factor = smoothstep(0.3, 0.8, life) * (1.0 - abs(VELOCITY.y) * 0.005);
	COLOR = mix(water_color, foam_color, foam_factor);
	COLOR.a *= life * life; // faster fade
	
	// Soft scale pulse
	float pulse = 1.0 + sin(TIME * 6.0 + CUSTOM.x * 15.0) * 0.1 * life;
	TRANSFORM[0].x *= pulse;
	TRANSFORM[1].y *= pulse;
	
	// Gravity-like fall with damping
	VELOCITY.y += 60.0 * DELTA;
	VELOCITY *= 1.0 - 2.0 * DELTA;
}
