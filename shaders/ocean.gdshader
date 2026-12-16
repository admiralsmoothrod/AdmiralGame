shader_type spatial;
render_mode unshaded, cull_back, blend_mix, depth_draw_never, shadows_disabled;

// Per-pixel colour from the analytical Gerstner slope. Mesh normals are not
// used. Positions passed to sin() are a small camera-local offset plus a
// phase wrapped on the CPU, so ANGLE / mediump cannot quantize them into cells.

uniform float wave_time = 0.0;
uniform vec2 cam_xz = vec2(0.0);
uniform vec2 wind_dir = vec2(1.0, 0.0);
uniform vec3 sun_dir = vec3(-0.3, 0.86, -0.4);
uniform float world_seed = 1.0;
uniform float amp0 = 12.0;
uniform float amp1 = 5.5;
uniform float amp2 = 1.8;
uniform float amp3 = 0.7;
uniform float amp4 = 0.0;
uniform float len0 = 540.0;
uniform float len1 = 270.0;
uniform float len2 = 110.0;
uniform float len3 = 58.0;
uniform float len4 = 40.0;
uniform float steep0 = 0.15;
uniform float steep1 = 0.12;
uniform float steep2 = 0.08;
uniform float steep3 = 0.06;
uniform float steep4 = 0.0;
uniform float phase0 = 0.35;
uniform float phase1 = 1.9;
uniform float phase2 = 3.4;
uniform float phase3 = 0.8;
uniform float phase4 = 0.0;
uniform float spd0 = 0.38;
uniform float spd1 = 0.62;
uniform float spd2 = 1.05;
uniform float spd3 = 1.45;
uniform float spd4 = 0.0;
uniform float ang0 = 0.0;
uniform float ang1 = 0.26;
uniform float ang2 = -0.7;
uniform float ang3 = 1.2;
uniform float ang4 = 0.0;
uniform float cam_phase0 = 0.0;
uniform float cam_phase1 = 0.0;
uniform float cam_phase2 = 0.0;
uniform float cam_phase3 = 0.0;
uniform float cam_phase4 = 0.0;
uniform float bed_b1 = 0.0;
uniform float bed_b2 = 0.0;
uniform float bed_r1 = 0.0;
uniform float bed_r2 = 0.0;
uniform vec2 shoal0 = vec2(0.0);
uniform vec2 shoal1 = vec2(0.0);
uniform float streak_phase = 0.0;
uniform float rip_phase = 0.0;
uniform vec3 deep_color : source_color = vec3(0.01, 0.06, 0.13);
uniform vec3 shoal_color : source_color = vec3(0.04, 0.48, 0.5);
uniform vec3 sky_color : source_color = vec3(0.64, 0.76, 0.86);
uniform vec3 foam_color : source_color = vec3(0.9, 0.95, 0.96);
uniform sampler2D screen_tex : hint_screen_texture, filter_linear;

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

void wave(vec2 local, float ang, float amp, float len, float steep, float phase, float spd, float cam_phase, inout vec3 tx, inout vec3 tz, inout vec2 shift, inout float height) {
	if (amp < 0.001) {
		return;
	}
	vec2 dir = vec2(cos(ang), sin(ang));
	float k = TAU / len;
	float f = k * dot(dir, local) + cam_phase - wave_time * spd + phase;
	float s = sin(f);
	float c = cos(f);
	float dfx = k * dir.x;
	float dfz = k * dir.y;
	float scale = steep * amp;
	tx.x += dir.x * scale * (-s) * dfx;
	tx.y += amp * c * dfx;
	tx.z += dir.y * scale * (-s) * dfx;
	tz.x += dir.x * scale * (-s) * dfz;
	tz.y += amp * c * dfz;
	tz.z += dir.y * scale * (-s) * dfz;
	shift += dir * scale * c;
	height += amp * s;
}

void waves(vec2 local, inout vec3 tx, inout vec3 tz, inout vec2 shift, inout float height) {
	wave(local, ang0, amp0, len0, steep0, phase0, spd0, cam_phase0, tx, tz, shift, height);
	wave(local, ang1, amp1, len1, steep1, phase1, spd1, cam_phase1, tx, tz, shift, height);
	wave(local, ang2, amp2, len2, steep2, phase2, spd2, cam_phase2, tx, tz, shift, height);
	wave(local, ang3, amp3, len3, steep3, phase3, spd3, cam_phase3, tx, tz, shift, height);
	wave(local, ang4, amp4, len4, steep4, phase4, spd4, cam_phase4, tx, tz, shift, height);
}

void vertex() {
	highp vec2 local = VERTEX.xz;
	vec3 tx = vec3(1.0, 0.0, 0.0);
	vec3 tz = vec3(0.0, 0.0, 1.0);
	vec2 shift = vec2(0.0);
	float height = 0.0;
	waves(local, tx, tz, shift, height);
	local_xz = local;
	VERTEX = vec3(local.x + shift.x, height, local.y + shift.y);
}

void fragment() {
	highp vec2 local = local_xz;
	vec3 tx = vec3(1.0, 0.0, 0.0);
	vec3 tz = vec3(0.0, 0.0, 1.0);
	vec2 shift = vec2(0.0);
	float height = 0.0;
	waves(local, tx, tz, shift, height);
	vec3 n = normalize(cross(tz, tx));
	float rip = sin(local.x * 0.73 + local.y * 0.19 + rip_phase + wave_time * 0.12);
	float rip2 = sin(local.x * 1.181 - local.y * 0.47 + rip_phase * 1.618 + wave_time * 0.07);
	n = normalize(n + vec3(-rip * 0.012 - rip2 * 0.008, 0.0, rip * 0.008 - rip2 * 0.01));

	float total = max(amp0 + amp1 + amp2 + amp3 + amp4, 0.001);
	float crest = clamp(height / total * 0.5 + 0.5, 0.0, 1.0);
	float bed = bed_height(local);
	float depth = clamp(height - bed, 0.4, 50.0);

	vec2 wind = wind_dir;
	if (length(wind) < 0.001) {
		wind = vec2(1.0, 0.0);
	}
	wind = normalize(wind);
	float along = dot(local, wind) * 0.045 + streak_phase + wave_time * 0.03;
	float streak = smoothstep(0.64, 0.92, crest);
	streak *= smoothstep(0.58, 0.9, 0.5 + 0.5 * sin(along));
	streak = clamp(streak, 0.0, 0.5);

	vec3 view_dir = normalize(CAMERA_POSITION_WORLD - vec3(cam_xz.x + local.x + shift.x, height, cam_xz.y + local.y + shift.y));
	float fres = pow(1.0 - clamp(dot(n, view_dir), 0.0, 1.0), 5.0);
	vec3 water = mix(shoal_color, deep_color, clamp(depth / 24.0, 0.0, 1.0));
	float patch = 0.5 + 0.5 * sin(local.x * 0.0026 + bed_b1) * sin(local.y * 0.00215 + bed_b2);
	water = mix(water, water * vec3(0.8, 0.95, 1.08), patch * 0.18);
	water = mix(water, sky_color, fres * 0.26);
	vec3 half_dir = normalize(normalize(sun_dir) + view_dir);
	float glitter = pow(clamp(dot(n, half_dir), 0.0, 1.0), 110.0);
	water += vec3(1.0, 0.98, 0.9) * glitter * 0.85;
	water = mix(water, foam_color, streak);

	float shore = exp(-depth * 0.08);
	vec2 refr = n.xz * shore * 0.01;
	vec3 behind = texture(screen_tex, SCREEN_UV + refr).rgb;
	float cover = mix(0.32, 0.92, clamp(depth / 18.0, 0.0, 1.0));
	cover = mix(cover, 0.96, fres * 0.3);
	ALBEDO = mix(behind, water, cover);
	ALPHA = 1.0;
}
