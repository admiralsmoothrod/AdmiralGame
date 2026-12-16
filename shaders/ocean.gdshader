shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

uniform float wave_time = 0.0;
uniform float amp0 = 0.0;
uniform float amp1 = 0.0;
uniform float amp2 = 0.0;
uniform float amp3 = 0.0;
uniform float amp4 = 0.0;
uniform float len0 = 118.0;
uniform float len1 = 68.0;
uniform float len2 = 39.0;
uniform float len3 = 23.0;
uniform float len4 = 15.0;
uniform float steep0 = 0.42;
uniform float steep1 = 0.38;
uniform float steep2 = 0.34;
uniform float steep3 = 0.28;
uniform float steep4 = 0.22;
uniform float phase0 = 0.4;
uniform float phase1 = 2.1;
uniform float phase2 = 4.3;
uniform float phase3 = 1.2;
uniform float phase4 = 5.5;
uniform float spd0 = 0.85;
uniform float spd1 = 1.15;
uniform float spd2 = 1.45;
uniform float spd3 = 1.8;
uniform float spd4 = 2.15;
uniform float ang0 = 0.0;
uniform float ang1 = 0.55;
uniform float ang2 = -0.48;
uniform float ang3 = 1.25;
uniform float ang4 = -1.55;
uniform vec3 sun_dir = vec3(-0.3, 0.86, -0.4);
uniform vec3 deep_color : source_color = vec3(0.02, 0.09, 0.16);
uniform vec3 shoal_color : source_color = vec3(0.05, 0.32, 0.36);
uniform vec3 sky_color : source_color = vec3(0.62, 0.74, 0.84);
uniform vec3 foam_color : source_color = vec3(0.86, 0.93, 0.94);
uniform vec3 crest_tint : source_color = vec3(0.18, 0.55, 0.42);
uniform sampler2D detail_a : repeat_enable, filter_linear;
uniform sampler2D detail_b : repeat_enable, filter_linear;

varying vec3 world_pos;
varying float crest;

void accumulate(inout vec3 pos, vec2 xz, float ang, float amp, float len, float steep, float phase, float spd) {
	if (amp < 0.001) {
		return;
	}
	vec2 dir = vec2(cos(ang), sin(ang));
	float k = TAU / len;
	float f = k * dot(dir, xz) - wave_time * spd + phase;
	float along = steep * amp * cos(f);
	pos.x += dir.x * along;
	pos.z += dir.y * along;
	pos.y += amp * sin(f);
}

vec3 displaced(vec2 xz) {
	vec3 pos = vec3(xz.x, 0.0, xz.y);
	accumulate(pos, xz, ang0, amp0, len0, steep0, phase0, spd0);
	accumulate(pos, xz, ang1, amp1, len1, steep1, phase1, spd1);
	accumulate(pos, xz, ang2, amp2, len2, steep2, phase2, spd2);
	accumulate(pos, xz, ang3, amp3, len3, steep3, phase3, spd3);
	accumulate(pos, xz, ang4, amp4, len4, steep4, phase4, spd4);
	return pos;
}

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	vec2 xz = origin.xz + VERTEX.xz;
	vec3 pos = displaced(xz);
	float total = max(amp0 + amp1 + amp2 + amp3 + amp4, 0.001);
	crest = clamp(pos.y / total, 0.0, 1.0);
	world_pos = pos;
	VERTEX = pos - origin;
}

void fragment() {
	vec3 px = displaced(world_pos.xz + vec2(0.65, 0.0));
	vec3 pz = displaced(world_pos.xz + vec2(0.0, 0.65));
	vec3 n = normalize(vec3(world_pos.y - px.y, 0.65, world_pos.y - pz.y));
	vec2 scroll_a = world_pos.xz * 0.091 + vec2(wave_time * 0.02, wave_time * 0.007);
	vec2 scroll_b = world_pos.xz * 0.1472 + vec2(-wave_time * 0.013, wave_time * 0.021);
	vec3 na = texture(detail_a, scroll_a).xyz * 2.0 - 1.0;
	vec3 nb = texture(detail_b, scroll_b).xyz * 2.0 - 1.0;
	n = normalize(n + vec3(na.x, na.y, na.z) * 0.1 + vec3(nb.x, nb.y, nb.z) * 0.07);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);

	float basin = 0.5 + 0.5 * sin(world_pos.x * 0.0047 + world_pos.z * 0.0029);
	basin = mix(basin, 0.5 + 0.5 * sin(world_pos.x * 0.0021 - world_pos.z * 0.0053), 0.45);
	vec3 water = mix(shoal_color, deep_color, clamp(0.35 + basin * 0.5 - crest * 0.25, 0.0, 1.0));
	float foam = smoothstep(0.62, 0.9, crest);
	vec3 view_dir = normalize(CAMERA_POSITION_WORLD - world_pos);
	float ndv = clamp(dot(n, view_dir), 0.0, 1.0);
	float fres = pow(1.0 - ndv, 4.0);
	water = mix(water, sky_color, fres * 0.72);
	vec3 half_dir = normalize(normalize(sun_dir) + view_dir);
	float spec = pow(clamp(dot(n, half_dir), 0.0, 1.0), 96.0);
	float sss = pow(crest, 1.6) * clamp(dot(n, normalize(sun_dir)), 0.0, 1.0);
	ALBEDO = mix(water, foam_color, foam);
	ROUGHNESS = mix(0.07, 0.55, foam);
	METALLIC = 0.0;
	SPECULAR = 0.55;
	EMISSION = crest_tint * sss * 0.55 + vec3(spec) * 0.35 + foam_color * foam * 0.15;
}
