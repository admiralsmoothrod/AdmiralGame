shader_type particles;

// Projectile / wake trail particle shader for Godot 4
// Works best when GPUParticles2D has trails enabled.
// Particles stretch and fade along the movement direction.

uniform vec4 head_color : source_color = vec4(1.0, 0.85, 0.4, 1.0);
uniform vec4 tail_color : source_color = vec4(0.6, 0.3, 0.1, 0.0);
uniform float stretch_amount : hint_range(0.5, 4.0) = 1.8;
uniform float fade_power : hint_range(0.5, 3.0) = 1.5;

void process() {
	float life = COLOR.a;
	
	// Color gradient from head (new) to tail (old)
	COLOR = mix(tail_color, head_color, pow(life, fade_power));
	COLOR.a *= life;
	
	// Stretch particle along velocity for trail look
	float speed = length(VELOCITY);
	if (speed > 1.0) {
		vec2 dir = VELOCITY / speed;
		float stretch = 1.0 + speed * 0.008 * stretch_amount;
		
		// Orient and scale along direction
		TRANSFORM[0] = vec2(dir.x * stretch, dir.y * stretch) * 4.0;
		TRANSFORM[1] = vec2(-dir.y, dir.x) * 2.0;
	}
	
	// Gentle drag so older particles slow down
	VELOCITY *= 1.0 - 1.5 * DELTA;
}
