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
	vec2 wind = normalize(wind_dir + vec2(0.001));
	vec2 across = vec2(-wind.y, wind.x);
	float primary = sin(dot(world, wind) * 1.35 + TIME * 0.38);
	float cross = sin(dot(world, across) * 1.9 - TIME * 0.27);
	float chop = sin(dot(world, normalize(wind + across)) * 3.1 + TIME * 0.62);
	float fine = 0.0;
	if (detail > 0.7) {
		fine = sin(dot(world, wind) * 6.4 + TIME * 0.9) * 0.12;
	}
	return primary * 0.52 + cross * 0.3 + chop * 0.16 + fine;
}

void fragment() {
	vec2 world = UV * vec2(96.0, 60.0) + scroll;
	float depth = noise(world * 0.13);
	depth = mix(depth, noise(world * 0.045 + vec2(2.0, 5.0)), 0.55);
	float shoal = smoothstep(0.28, 0.72, depth);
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
	water *= 0.8 + 0.22 * ndl;
	float glitter = smoothstep(0.62, 0.92, noise(world * 1.7 + vec2(TIME * 0.15, -TIME * 0.08)));
	water += vec3(0.95, 0.97, 0.9) * spec * glitter * 0.42;

	float fres = pow(1.0 - clamp(normal.z, 0.0, 1.0), 1.6);
	water = mix(water, sky_color.rgb, fres * 0.38);

	float cau = sin(world.x * 8.5 + TIME * 0.8) * sin(world.y * 7.4 - TIME * 0.6);
	cau = smoothstep(0.35, 0.95, cau * 0.5 + 0.5);
	water += vec3(0.2, 0.35, 0.32) * cau * shoal * 0.28;

	float crest = smoothstep(0.58, 0.92, height * 0.5 + 0.5);
	float foam_mask = smoothstep(0.4, 0.78, noise(world * 2.6 + wind_dir * TIME * 0.15));
	water = mix(water, foam_color.rgb, crest * foam_mask * 0.72);

	float streak = smoothstep(0.78, 0.95, noise(world * vec2(1.2, 4.5) + vec2(0.0, TIME * 0.2)));
	water = mix(water, foam_color.rgb, streak * crest * 0.35);

	COLOR = vec4(water, 1.0);
}
