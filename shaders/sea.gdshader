shader_type canvas_item;

uniform vec4 deep_color : source_color = vec4(0.02, 0.14, 0.30, 1.0);
uniform vec4 mid_color : source_color = vec4(0.04, 0.32, 0.48, 1.0);
uniform vec4 foam_color : source_color = vec4(0.78, 0.92, 0.96, 1.0);
uniform vec2 scroll = vec2(0.0);

void fragment() {
	vec2 uv = UV * vec2(24.0, 16.0) + scroll;
	float swell = sin(uv.x * 1.6 + TIME * 0.4) * cos(uv.y * 1.35 - TIME * 0.3);
	float rip = sin((uv.x * 1.2 + uv.y) * 6.5 + TIME * 0.9);
	float chop = sin(uv.y * 4.0 + TIME * 0.6 + sin(uv.x * 2.4));
	float n = swell * 0.58 + rip * 0.3 + chop * 0.12;
	vec3 col = mix(deep_color.rgb, mid_color.rgb, clamp(n * 0.55 + 0.48, 0.0, 1.0));
	float crest = smoothstep(0.55, 0.92, swell * 0.5 + 0.5);
	col = mix(col, foam_color.rgb, crest * 0.28);
	COLOR = vec4(col, 1.0);
}
