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
	// Broad rolls and two banks. No tight sine grid, so the bottom does not
	// draw a field of circles with a cross between them.
	float basin = sin(local.x * 0.0022 + bed_b1) * sin(local.y * 0.0019 + bed_b2);
	float roll = sin(local.x * 0.0055 + bed_r1) * sin(local.y * 0.0048 + bed_r2);
	float d0 = length(local - shoal0);
	float d1 = length(local - shoal1);
	float bank = exp(-d0 * d0 / 140000.0) + 0.6 * exp(-d1 * d1 / 220000.0);
	return -48.0 + basin * 4.0 + roll * 3.0 + bank * 10.0;
}

void vertex() {
	highp vec2 local = VERTEX.xz;
	local_xz = local;
	VERTEX.y = bed_height(local);
}

void fragment() {
	highp vec2 local = local_xz;
	float h = bed_height(local);
	float hx = bed_height(local + vec2(2.0, 0.0));
	float hz = bed_height(local + vec2(0.0, 2.0));
	vec3 n = normalize(vec3(h - hx, 2.0, h - hz));
	float bank = clamp((h + 48.0) / 14.0, 0.0, 1.0);
	vec3 sand = vec3(0.16, 0.28, 0.26);
	vec3 deep = vec3(0.04, 0.10, 0.14);
	vec3 col = mix(deep, sand, bank);
	float ndl = clamp(dot(n, normalize(vec3(-0.35, 0.86, -0.28))), 0.0, 1.0);
	ALBEDO = col * (0.7 + 0.3 * ndl);
}
