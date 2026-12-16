shader_type canvas_item;

// Layered swell, computed normals, sun glitter, shoal caustics.
// One canvas pass on GL Compatibility. detail < 1 drops the finest octave.

uniform vec4 deep_color : source_color = vec4(0.012, 0.075, 0.16, 1.0);
uniform vec4 shoal_color : source_color = vec4(0.05, 0.42, 0.46, 1.0);
uniform vec4 mid_color : source_color = vec4(0.02, 0.2, 0.36, 1.0);
uniform vec4 sky_color : source_color = vec4(0.55, 0.68, 0.74, 1.0);
uniform vec4 foam_color : source_color = vec4(0.86, 0.93, 0.92, 1.0);
uniform vec2 scroll = vec2(0.0);
uniform vec2 sun_dir = vec2(-0.55, -0.78);
uniform vec2 wind_dir = vec2(1.0, 0.15);
uniform float detail = 1.0;

float swell(vec2 world) {
	vec2 wind = normalize(wind_dir + vec2(0.001));
	vec2 across = vec2(-wind.y, wind.x);
	// Incommensurate scales so the pattern does not tile into squares.
	float primary = sin(dot(world, wind) * 0.37 + TIME * 0.21);
	float cross = sin(dot(world, wind * 0.55 + across * 0.83) * 0.71 - TIME * 0.16);
	float chop = sin(dot(world, across * 1.07 + wind * 0.19) * 1.31 + TIME * 0.29);
	float fine = sin(dot(world, wind * 1.91 + across * 0.37) * 2.17 + TIME * 0.43) * 0.22;
	float sparkle = 0.0;
	if (detail > 0.7) {
		sparkle = sin(dot(world, wind * 3.7 + across * 1.13) * 4.03 - TIME * 0.67) * 0.08;
	}
	return primary * 0.46 + cross * 0.28 + chop * 0.16 + fine + sparkle;
}

void fragment() {
	vec2 world = UV * vec2(70.0, 44.0) + scroll;
	vec2 wind = normalize(wind_dir + vec2(0.001));
	vec2 across_foam = vec2(-wind.y, wind.x);
	float depth = sin(world.x * 0.031 + 1.7) * cos(world.y * 0.023 - 0.6);
	depth = depth * 0.5 + 0.5;
	depth = mix(depth, sin(world.x * 0.07 - world.y * 0.05) * 0.5 + 0.5, 0.45);
	float shoal = smoothstep(0.34, 0.78, depth);
	vec3 water = mix(deep_color.rgb, shoal_color.rgb, shoal);
	water = mix(water, mid_color.rgb, 0.28);

	float height = swell(world);
	float step = 0.05;
	vec2 slope = vec2(height - swell(world + vec2(step, 0.0)), height - swell(world + vec2(0.0, step)));
	vec3 normal = normalize(vec3(slope * 6.5, 1.0));
	vec3 light = normalize(vec3(sun_dir, 0.9));
	vec3 view = vec3(0.0, 0.0, 1.0);
	vec3 half_vec = normalize(light + view);
	float ndl = clamp(dot(normal, light), 0.0, 1.0);
	float spec = pow(clamp(dot(normal, half_vec), 0.0, 1.0), 90.0);
	water *= 0.78 + 0.26 * ndl;
	water += vec3(0.98, 0.99, 0.93) * spec * 0.55;

	float fres = pow(1.0 - clamp(normal.z, 0.0, 1.0), 1.6);
	water = mix(water, sky_color.rgb, fres * 0.38);

	float cau = sin(world.x * 8.5 + TIME * 0.8) * sin(world.y * 7.4 - TIME * 0.6);
	cau = smoothstep(0.35, 0.95, cau * 0.5 + 0.5);
	water += vec3(0.2, 0.35, 0.32) * cau * shoal * 0.28;

	float crest = smoothstep(0.62, 0.9, height * 0.5 + 0.5);
	float foam_break = sin(dot(world, wind) * 2.6 + TIME * 0.4) * sin(dot(world, across_foam) * 1.4);
	float foam_mask = smoothstep(0.15, 0.85, foam_break * 0.5 + 0.5);
	water = mix(water, foam_color.rgb, crest * foam_mask * 0.55);

	COLOR = vec4(water, 1.0);
}
