shader_type particles;

// Basic GPU particle physics: gravity + air drag
// Debris and sparks fall realistically and slow down.

uniform vec2 gravity = vec2(0.0, 120.0);
uniform float drag : hint_range(0.0, 5.0) = 1.2;
uniform vec4 color_hot : source_color = vec4(1.0, 0.7, 0.25, 1.0);
uniform vec4 color_cool : source_color = vec4(0.5, 0.25, 0.1, 0.0);

void process() {
	CUSTOM.w += DELTA / max(LIFETIME, 0.001);
	float life = clamp(1.0 - CUSTOM.w, 0.0, 1.0);
	
	// Apply gravity
	VELOCITY.xy += gravity * DELTA;
	
	// Air drag (stronger at higher speeds)
	float speed = length(VELOCITY.xy);
	if (speed > 0.1) {
		VELOCITY.xy -= normalize(VELOCITY.xy) * speed * drag * DELTA;
	}
	
	// Color cools as it falls
	COLOR = mix(color_cool, color_hot, life);
	COLOR.a *= life;
	
	// Slight scale shrink
	float scale = 0.6 + life * 0.6;
	TRANSFORM[0] *= scale;
	TRANSFORM[1] *= scale;
	TRANSFORM[3].xy += VELOCITY.xy * DELTA;
}
