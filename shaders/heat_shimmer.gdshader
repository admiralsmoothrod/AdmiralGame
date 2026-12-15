shader_type particles;

uniform float heat_strength : hint_range(0.0, 3.0) = 1.2;
uniform vec4 core_color : source_color = vec4(1.0, 0.95, 0.55, 1.0);
uniform vec4 edge_color : source_color = vec4(1.0, 0.35, 0.08, 0.0);

void start() {
	float n = fract(sin(float(NUMBER) * 17.13) * 43758.5453);
	CUSTOM.x = n;
	CUSTOM.y = fract(sin(float(NUMBER) * 91.7) * 23421.631);
	CUSTOM.w = 0.0;
	VELOCITY = vec3((n - 0.5) * 80.0, -40.0 - CUSTOM.y * 70.0, 0.0);
}

void process() {
	CUSTOM.w += DELTA / max(LIFETIME, 0.001);
	float life = clamp(1.0 - CUSTOM.w, 0.0, 1.0);
	float heat = (1.0 - life) * heat_strength;
	COLOR = mix(edge_color, core_color, life);
	COLOR.rgb *= 1.0 + heat;
	COLOR.a *= life;
	VELOCITY.x += cos(TIME * 12.0 + CUSTOM.y) * 16.0 * DELTA;
	VELOCITY.y += sin(TIME * 9.0 + CUSTOM.x) * 12.0 * DELTA;
	TRANSFORM[3].xy += VELOCITY.xy * DELTA;
	float expand = mix(1.8, 0.35, life);
	TRANSFORM[0].xy = vec2(expand * 4.0, 0.0);
	TRANSFORM[1].xy = vec2(0.0, expand * 4.0);
}
