shader_type particles;

uniform float tumble_strength : hint_range(0.0, 15.0) = 4.0;
uniform float base_spin : hint_range(-10.0, 10.0) = 1.5;
uniform vec4 hot_color : source_color = vec4(1.0, 0.8, 0.3, 1.0);
uniform vec4 cool_color : source_color = vec4(0.6, 0.3, 0.15, 0.0);

void start() {
	float n = fract(sin(float(NUMBER) * 12.9898) * 43758.5453);
	float m = fract(sin(float(NUMBER) * 78.233) * 24634.6345);
	CUSTOM.x = n * 6.28318;
	CUSTOM.y = m * 2.0 - 1.0;
	CUSTOM.w = 0.0;
	float ang = n * 6.28318;
	VELOCITY = vec3(cos(ang), sin(ang), 0.0) * (20.0 + m * 60.0);
}

void process() {
	CUSTOM.w += DELTA / max(LIFETIME, 0.001);
	float life = clamp(1.0 - CUSTOM.w, 0.0, 1.0);
	float speed = length(VELOCITY.xy);
	COLOR = mix(cool_color, hot_color, life);
	COLOR.a *= life;
	TRANSFORM[3].xy += VELOCITY.xy * DELTA;
	float angle = CUSTOM.x + TIME * (base_spin + speed * 0.05 * tumble_strength) * CUSTOM.y;
	float c = cos(angle);
	float s = sin(angle);
	vec2 dir = speed > 1.0 ? VELOCITY.xy / speed : vec2(1.0, 0.0);
	float stretch = 1.0 + speed * 0.008;
	vec2 axis_x = dir * stretch * 5.0;
	vec2 axis_y = vec2(-dir.y, dir.x) * 3.0;
	TRANSFORM[0].xy = vec2(c * axis_x.x - s * axis_x.y, s * axis_x.x + c * axis_x.y);
	TRANSFORM[1].xy = vec2(c * axis_y.x - s * axis_y.y, s * axis_y.x + c * axis_y.y);
	VELOCITY.xy *= 1.0 - 0.4 * DELTA;
}
