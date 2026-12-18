shader_type canvas_item;
render_mode blend_mul;

uniform vec2 drift = vec2(0.0);
uniform float coverage = 0.5;
uniform float detail = 1.0;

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
		value += noise(p * 4.2) * 0.12;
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
	float cloud = smoothstep(0.46, 0.9, n);
	float center = length(UV - vec2(0.5));
	float clear = smoothstep(0.08, 0.36, center);
	float shade = mix(1.0, 0.72, cloud * coverage * mix(0.15, 1.0, clear));
	COLOR = vec4(vec3(shade), 1.0);
}
