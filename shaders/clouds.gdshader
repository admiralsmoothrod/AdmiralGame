shader_type canvas_item;

uniform vec2 drift = vec2(0.0);
uniform float coverage = 0.5;
uniform vec4 cloud_color : source_color = vec4(0.95, 0.96, 0.97, 1.0);
uniform float detail = 1.0;

// Small-range hash. sin() * 43758 overflows mediump and some desktop
// drivers, and the lattice of that value noise shows up as squares.
float hash(vec2 p) {
	vec2 q = fract(p * vec2(0.1031, 0.1030));
	q += dot(q, q.yx + 19.19);
	return fract(q.x * q.y);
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

float fbm(vec2 p) {
	float value = noise(p) * 0.55;
	value += noise(p * 2.1 + vec2(3.0, 1.0)) * 0.3;
	if (detail > 0.7) {
		value += noise(p * 4.2 + vec2(1.5, 4.0)) * 0.15;
	}
	return value;
}

float cloud_noise(vec2 p) {
	float n = fbm(p);
	n += fbm(p + vec2(0.37, 0.13));
	n += fbm(p + vec2(-0.21, 0.33));
	n += fbm(p + vec2(0.11, -0.29));
	return n * 0.25;
}

void fragment() {
	vec2 uv = UV * vec2(5.5, 3.4) + drift;
	float n = cloud_noise(uv);
	float cloud = smoothstep(0.42, 0.86, n);
	float center = length(UV - vec2(0.5));
	float clear = smoothstep(0.04, 0.32, center);
	float edge = smoothstep(0.0, 0.08, min(min(UV.x, 1.0 - UV.x), min(UV.y, 1.0 - UV.y)));
	float alpha = cloud * coverage * mix(0.08, 1.0, clear) * edge;
	vec3 col = mix(cloud_color.rgb * 0.85, cloud_color.rgb, smoothstep(0.5, 0.8, n));
	COLOR = vec4(col, alpha);
}
