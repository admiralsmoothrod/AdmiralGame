shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;

uniform float world_seed = 1.0;
uniform float wave_time = 0.0;
uniform float bed_b1 = 0.0;
uniform float bed_b2 = 0.0;
uniform float bed_r1 = 0.0;
uniform float bed_r2 = 0.0;
uniform vec2 shoal0 = vec2(0.0);
uniform vec2 shoal1 = vec2(0.0);
uniform float rip_phase = 0.0;
uniform vec3 sand_color : source_color = vec3(0.64, 0.55, 0.36);
uniform vec3 rock_color : source_color = vec3(0.33, 0.35, 0.36);
uniform vec3 coral_color : source_color = vec3(0.64, 0.3, 0.24);
uniform vec3 kelp_color : source_color = vec3(0.06, 0.25, 0.12);

varying highp vec2 local_xz;

float bed_height(vec2 local) {
	float basin = sin(local.x * 0.0038 + bed_b1) * sin(local.y * 0.0031 + bed_b2);
	float reef = sin(local.x * 0.017 + bed_r1) * sin(local.y * 0.015 + bed_r2);
	reef = pow(max(reef, 0.0), 8.0);
	float d0 = length(local - shoal0);
	float d1 = length(local - shoal1);
	float shoal = exp(-d0 * d0 / 28000.0) + 0.7 * exp(-d1 * d1 / 42000.0);
	return min(-38.0 + basin * 5.0 + reef * 16.0 + shoal * 32.0, -3.4);
}

void vertex() {
	highp vec2 local = VERTEX.xz;
	local_xz = local;
	VERTEX.y = bed_height(local);
}

void fragment() {
	highp vec2 local = local_xz;
	float h = bed_height(local);
	float reef = sin(local.x * 0.017 + bed_r1) * sin(local.y * 0.015 + bed_r2);
	reef = pow(max(reef, 0.0), 3.0);
	float hx = bed_height(local + vec2(0.4, 0.0));
	float hz = bed_height(local + vec2(0.0, 0.4));
	vec3 n = normalize(vec3(h - hx, 0.4, h - hz));
	float rip = 0.5 + 0.5 * sin(local.x * 2.6 + local.y * 0.4 + rip_phase);
	vec3 sand = sand_color * (0.94 + 0.06 * rip);
	vec3 col = mix(sand, rock_color, smoothstep(0.2, 0.6, reef * 4.0));
	float coral = smoothstep(0.4, 0.75, reef * 3.2) * smoothstep(0.4, 0.85, 0.5 + 0.5 * sin(local.x * 0.21 + bed_r2));
	col = mix(col, coral_color, coral * 0.8);
	float grass = smoothstep(0.6, 0.95, 0.5 + 0.5 * sin(local.x * 0.85 + rip_phase)) * clamp((h + 14.0) / 8.0, 0.0, 1.0);
	col = mix(col, kelp_color, grass * 0.72);
	col *= mix(0.25, 1.0, clamp((h + 42.0) / 34.0, 0.0, 1.0));
	float cau = pow(max(0.55 + 0.3 * sin(local.x * 0.33 + wave_time * 0.65 + bed_b1) + 0.3 * sin(local.y * 0.27 - wave_time * 0.5 + bed_b2), 0.0), 3.0);
	col += cau * vec3(0.2, 0.18, 0.08) * clamp((h + 12.0) / 9.0, 0.0, 1.0);
	float ndl = clamp(dot(n, normalize(vec3(-0.35, 0.86, -0.28))), 0.0, 1.0);
	ALBEDO = col * (0.42 + 0.58 * ndl);
}
