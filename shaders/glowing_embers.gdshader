shader_type particles;

// Advanced glowing ember / explosion particle shader for Godot 4 GPUParticles2D
// Use as the material on a GPUParticles2D (or via ShaderMaterial in process)

uniform float glow_intensity : hint_range(0.0, 5.0) = 2.0;
uniform vec4 hot_color : source_color = vec4(1.0, 0.8, 0.3, 1.0);
uniform vec4 cool_color : source_color = vec4(0.8, 0.2, 0.05, 0.0);
uniform float flicker_speed = 8.0;

void start() {
	// Initial particle state can be set here if needed
}

void process() {
	// Custom lifetime-based color and scale
	float life = COLOR.a; // remaining lifetime fraction (1 = just spawned, 0 = dying)
	
	// Flicker
	float flicker = 0.8 + 0.2 * sin(TIME * flicker_speed + CUSTOM.x * 20.0);
	
	// Color transition
	COLOR = mix(cool_color, hot_color, life * flicker);
	COLOR.rgb *= glow_intensity * life;
	
	// Slight upward bias + turbulence
	VELOCITY.y -= 15.0 * DELTA;
	VELOCITY.x += sin(TIME * 5.0 + CUSTOM.y * 10.0) * 8.0 * DELTA;
}
