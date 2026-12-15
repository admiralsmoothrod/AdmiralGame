shader_type particles;

// Soft foam wake trail shader (continuous ship trail)
// Designed for longer lifetime particles that fade into water

uniform vec4 foam_color : source_color = vec4(0.95, 0.98, 1.0, 0.7);
uniform vec4 water_color : source_color = vec4(0.5, 0.7, 0.9, 0.0);
uniform float wave_speed = 3.0;

void process() {
	float life = COLOR.a;
	
	// Soft foam to transparent water
	float foam = smoothstep(0.2, 0.7, life);
	COLOR = mix(water_color, foam_color, foam);
	COLOR.a *= pow(life, 1.2);
	
	// Gentle side-to-side wave
	float wave = sin(TIME * wave_speed + CUSTOM.x * 8.0) * 4.0;
	VELOCITY.x += wave * DELTA;
	
	// Slow expansion
	float expand = 1.0 + (1.0 - life) * 0.6;
	TRANSFORM[0] *= expand;
	TRANSFORM[1] *= expand;
	
	// Light damping
	VELOCITY *= 1.0 - 0.8 * DELTA;
}
