shader_type canvas_item;

uniform float strength = 0.22;

void fragment() {
	vec2 uv = UV - vec2(0.5);
	float vig = smoothstep(0.28, 0.85, length(uv) * 1.35);
	vec3 haze = vec3(0.55, 0.64, 0.7);
	COLOR = vec4(haze, vig * strength * 0.55);
}
