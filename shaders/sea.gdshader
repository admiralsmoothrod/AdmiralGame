shader_type canvas_item;

// One canvas pass. Depth, swell, and foam are math only, so this stays cheap
// on the GL Compatibility renderer.

uniform vec4 deep_color : source_color = vec4(0.012, 0.07, 0.15, 1.0);
uniform vec4 shoal_color : source_color = vec4(0.07, 0.36, 0.4, 1.0);
uniform vec4 mid_color : source_color = vec4(0.02, 0.22, 0.38, 1.0);
uniform vec4 foam_color : source_color = vec4(0.78, 0.9, 0.88, 1.0);
uniform vec2 scroll = vec2(0.0);
uniform vec2 sun_dir = vec2(-0.55, -0.72);

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash(cell);
	float b = hash(cell + vec2(1.0, 0.0));
	float c = hash(cell + vec2(0.0, 1.0));
	float d = hash(cell + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float swell(vec2 world) {
	float primary = sin(world.x * 1.55 + TIME * 0.32) * cos(world.y * 1.15 - TIME * 0.2);
	float cross = sin((world.x * 0.7 + world.y) * 2.2 + TIME * 0.46);
	return primary * 0.68 + cross * 0.32;
}

void fragment() {
	vec2 world = UV * vec2(26.0, 16.0) + scroll;
	float depth = noise(world * 0.16);
	depth = mix(depth, noise(world * 0.055 + vec2(3.0, 1.4)), 0.6);
	vec3 water = mix(deep_color.rgb, shoal_color.rgb, smoothstep(0.2, 0.62, depth));
	water = mix(water, mid_color.rgb, 0.22);

	float height = swell(world);
	float step = 0.045;
	vec2 slope = vec2(height - swell(world + vec2(step, 0.0)), height - swell(world + vec2(0.0, step)));
	vec3 normal = normalize(vec3(slope * 5.5, 1.0));
	vec3 light = normalize(vec3(sun_dir, 0.85));
	float sun = clamp(dot(normal, light), 0.0, 1.0);
	water *= 0.72 + 0.38 * sun;
	water += vec3(0.16, 0.2, 0.18) * pow(sun, 6.0);

	float crest = smoothstep(0.62, 0.96, height * 0.5 + 0.5);
	float foam_mask = smoothstep(0.42, 0.82, noise(world * 3.2 + vec2(TIME * 0.12, -TIME * 0.08)));
	water = mix(water, foam_color.rgb, crest * foam_mask * 0.8);

	float fleck = smoothstep(0.86, 0.98, noise(world * 7.0 + vec2(0.0, TIME * 0.18)));
	water = mix(water, foam_color.rgb, fleck * 0.07);

	COLOR = vec4(water, 1.0);
}
