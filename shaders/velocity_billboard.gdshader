shader_type particles;

// Billboard-style velocity alignment with optional stretch
// Particles stay camera-facing but can still stretch along velocity.
// Useful when you want soft sprites that still show direction.

uniform sampler2D particle_texture : filter_linear;
uniform vec4 color_start : source_color = vec4(1.0, 0.8, 0.3, 1.0);
uniform vec4 color_end : source_color = vec4(0.4, 0.2, 0.1, 0.0);
uniform float stretch_factor : hint_range(0.0, 4.0) = 1.5;

void process() {
	float life = COLOR.a;
	COLOR = mix(color_end, color_start, life);
	COLOR.a *= life;
	
	float speed = length(VELOCITY);
	if (speed > 1.0 && stretch_factor > 0.0) {
		vec2 dir = normalize(VELOCITY);
		float stretch = 1.0 + speed * 0.01 * stretch_factor;
		
		// Partial alignment: keep some billboard feel while stretching
		TRANSFORM[0] = mix(vec2(1.0, 0.0), dir, 0.7) * stretch * 4.0;
		TRANSFORM[1] = vec2(-dir.y, dir.x) * 3.0;
	}
}
