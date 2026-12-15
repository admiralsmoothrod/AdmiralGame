shader_type particles;

// Heat distortion / shimmer style particle (good for explosions and muzzle flashes)
// Combines bright core with outer shimmer

uniform float heat_strength : hint_range(0.0, 3.0) = 1.2;
uniform vec4 core_color : source_color = vec4(1.0, 0.9, 0.4, 1.0);
uniform vec4 edge_color : source_color = vec4(1.0, 0.3, 0.1, 0.0);

void process() {
	float life = COLOR.a;
	
	// Radial falloff simulation via custom
	float dist = length(VELOCITY) * 0.01;
	float heat = (1.0 - life) * heat_strength;
	
	COLOR = mix(edge_color, core_color, life);
	COLOR.rgb *= 1.0 + heat;
	COLOR.a *= life;
	
	// Expanding + slight rotation
	float expand = 1.0 + (1.0 - life) * 0.4;
	TRANSFORM[0] *= expand;
	TRANSFORM[1] *= expand;
	
	// Turbulent velocity
	VELOCITY.x += cos(TIME * 12.0 + CUSTOM.y) * 20.0 * DELTA;
	VELOCITY.y += sin(TIME * 9.0 + CUSTOM.x) * 15.0 * DELTA;
}
