shader_type spatial;
render_mode world_vertex_coords, depth_draw_always, shadows_disabled;
/**
 * Water lighting model roughly follows the 2019 GDC talk: "Wakes, Explosions and Lighting: Interactive Water Simulation in Atlas".
 * Source: https://gpuopen.com/gdc-presentations/2019/gdc-2019-agtd6-interactive-water-simulation-in-atlas.pdf
 */

#define MAX_CASCADES 8    // I am unsure how to generalize this.
#define REFLECTANCE  0.02 // Reflectance from air to water (eta=1.33).

global uniform vec4 water_color : source_color;
global uniform vec4 foam_color : source_color;
uniform vec3 depth_color_consumption = vec3(7.5, 22.0, 38.0);


uniform float roughness : hint_range(0.0, 1.0) = 0.4;
uniform float normal_strength : hint_range(0.0, 1.0) = 1.0; // Global normal strength
uniform sampler2D foam_noise_tex : repeat_enable, filter_linear_mipmap;

uniform sampler2D depth_texture : hint_depth_texture, filter_linear_mipmap;
uniform sampler2D screen_texture : hint_screen_texture, filter_linear_mipmap;

group_uniforms cascade_data;
uniform vec4 map_scales[MAX_CASCADES];               // Scales for displacement/normal maps. Packed: [uv scale, displacement scale, normal scale]
global uniform uint num_cascades;
global uniform sampler2DArray displacements : filter_linear_mipmap, repeat_enable;
global uniform sampler2DArray normals : filter_linear_mipmap, repeat_enable;


varying float wave_height;
varying float foam_factor;
varying float fresnel;

void vertex() {
	UV = VERTEX.xz;
	// The camera is hundreds of metres up, so the old 512 m falloff flattened
	// the whole frame. Keep displacement across the visible sea.
	float distance_cam = length(VERTEX.xz - CAMERA_POSITION_WORLD.xz);
	float distance_factor = 1.0;
	if (distance_cam > 2200.0) {
		distance_factor = clamp(1.0 - (distance_cam - 2200.0) / 800.0, 0.0, 1.0);
	}
	vec3 displacement = vec3(0);
	for (uint i = 0U; i < num_cascades; ++i) {
		vec4 scales = map_scales[i];
		displacement += texture(displacements, vec3(UV*scales.xy, float(i))).xyz * scales.z;
	}
	VERTEX += displacement * distance_factor;
	wave_height = displacement.y;
}

/** Filter weights for a cubic B-spline. */
vec4 cubic_weights(float a) {
	float a2 = a*a;
	float a3 = a2*a;

	float w0 =-a3     + a2*3.0 - a*3.0 + 1.0;
	float w1 = a3*3.0 - a2*6.0         + 4.0;
	float w2 =-a3*3.0 + a2*3.0 + a*3.0 + 1.0;
	float w3 = a3;
	return vec4(w0, w1, w2, w3) / 6.0;
}

/** Performs bicubic B-spline filtering on the provided sampler. */
// Source: https://developer.nvidia.com/gpugems/gpugems2/part-iii-high-quality-rendering/chapter-20-fast-third-order-texture-filtering
vec4 texture_bicubic(in sampler2DArray sampler, in vec3 uvw) {
	vec2 dims = vec2(textureSize(sampler, 0).xy);
	vec2 dims_inv = 1.0 / dims;
	uvw.xy = uvw.xy*dims + 0.5;

	vec2 fuv = fract(uvw.xy);
	vec4 wx = cubic_weights(fuv.x);
	vec4 wy = cubic_weights(fuv.y);

	vec4 g = vec4(wx.xz + wx.yw, wy.xz + wy.yw);
	vec4 h = (vec4(wx.yw, wy.yw) / g + vec2(-1.5, 0.5).xyxy + floor(uvw.xy).xxyy)*dims_inv.xxyy;
	vec2 w = g.xz / (g.xz + g.yw);
	return mix(
		mix(texture(sampler, vec3(h.yw, uvw.z)), texture(sampler, vec3(h.xw, uvw.z)), w.x),
		mix(texture(sampler, vec3(h.yz, uvw.z)), texture(sampler, vec3(h.xz, uvw.z)), w.x), w.y);
}

void fragment() {
	float map_size = float(textureSize(normals, 0).x);
	float dist = length(VERTEX.xz - CAMERA_POSITION_WORLD.xz);
	// Read foam and normal information from normal maps.
	vec2 slope = vec2(0.0);
	float foam_acc = 0.0;
	for (uint i = 0U; i < num_cascades; ++i) {
		vec4 scales = map_scales[i];
		vec3 coords = vec3(UV * scales.xy, float(i));
		float ppm = map_size * min(scales.x, scales.y);
		vec4 sample_n = mix(texture_bicubic(normals, coords), texture(normals, coords), min(1.0, ppm * 0.1));
		slope += sample_n.xy * scales.w;
		// Crest foam follows the long swell. Short tiles only whisper, so a
		// repeating chop pattern does not paint a lattice.
		float tile = 1.0 / max(scales.x, 0.0001);
		float weight = mix(0.2, 1.0, smoothstep(50.0, 320.0, tile));
		foam_acc = max(foam_acc, sample_n.a * weight);
	}
	float foam_noise = texture(foam_noise_tex, UV * 0.0015).r;
	foam_factor = smoothstep(0.28, 0.92, foam_acc) * mix(0.45, 1.0, foam_noise);
	float crest_mask = smoothstep(-0.15, 0.55, wave_height / 12.0);
	foam_factor *= mix(0.25, 1.0, crest_mask);
	foam_factor *= dist < 1800.0 ? 1.0 : exp(-(dist - 1800.0) * 0.004);
	vec3 gradient = vec3(slope, foam_acc);

	// Top-down: the seabed is only a few metres under the surface, while the
	// camera is hundreds of metres up. Measure that gap in view space.
	float depth_tex = texture(depth_texture, SCREEN_UV).r;
	vec4 bed_pos = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth_tex, 1.0);
	bed_pos.xyz /= bed_pos.w;
	float gap = abs(bed_pos.z - VERTEX.z);
	float shore = exp(-max(gap - 1.5, 0.0) / 14.0);
	ALPHA = mix(0.28, 0.94, 1.0 - shore);
	float shore_edge = clamp(fwidth(shore) * 22.0, 0.0, 1.0);
	if (shore_edge > 0.08) {
		foam_factor = max(foam_factor, shore_edge * 0.85);
	}
	vec2 refr = gradient.xy * shore * 0.02;
	vec3 screen_albedo = texture(screen_texture, SCREEN_UV + refr).rgb;
	float absorb_r = 1.0 - exp(-gap / max(depth_color_consumption.r, 0.5));
	float absorb_g = 1.0 - exp(-gap / max(depth_color_consumption.g, 0.5));
	float absorb_b = 1.0 - exp(-gap / max(depth_color_consumption.b, 0.5));
	vec3 tinted = screen_albedo * vec3(1.0 - absorb_r, 1.0 - absorb_g * 0.35, 1.0 - absorb_b * 0.15);
	vec3 depth_water_color = mix(tinted, water_color.rgb, 1.0 - shore * 0.85);
	float crest = clamp(wave_height / 16.0, -0.4, 0.55);
	depth_water_color *= 1.0 + crest * 0.18;
	vec3 shoal_tint = vec3(0.25, 0.78, 0.74);
	depth_water_color = mix(depth_water_color, shoal_tint, shore * 0.8);
	ALBEDO = mix(depth_water_color, foam_color.rgb, clamp(foam_factor, 0.0, 1.0));
	fresnel = mix(pow(1.0 - dot(VIEW, NORMAL), 5.0*exp(-2.69*roughness)) / (1.0 + 22.7*pow(roughness, 1.5)), 1.0, REFLECTANCE);
	ROUGHNESS = (1.0 - fresnel) * foam_factor + 0.4; // Roughness is proportional to foam/fog amount and fresnel.
	
	slope *= normal_strength;
	NORMAL = (VIEW_MATRIX * vec4(normalize(vec3(-slope.x, 1.0, -slope.y)), 0.0)).xyz;

}

float smith_masking_shadowing(in float cos_theta, in float alpha) {
	float a = cos_theta / (alpha * sqrt(1.0 - cos_theta*cos_theta)); // Approximate: 1.0 / (alpha * tan(acos(cos_theta)))
	float a_sq = a*a;
	return a < 1.6 ? (1.0 - 1.259*a + 0.396*a_sq) / (3.535*a + 2.181*a_sq) : 0.0;
}

// Source: https://github.com/godotengine/godot/blob/7b56111c297f24304eb911fe75082d8cdc3d4141/drivers/gles3/shaders/scene.glsl#L995
float ggx_distribution(in float cos_theta, in float alpha) {
	float a_sq = alpha*alpha;
	float d = 1.0 + (a_sq - 1.0) * cos_theta * cos_theta;
	return a_sq / (PI * d*d);
}

void light() {
	vec3 halfway = normalize(LIGHT + VIEW);
	float dot_nl = max(dot(NORMAL, LIGHT), 2e-5);
	float dot_nv = max(dot(NORMAL, VIEW), 2e-5);

	// --- SPECULAR ---
	float light_mask = smith_masking_shadowing(roughness, dot_nv);
	float view_mask = smith_masking_shadowing(roughness, dot_nl);
	float microfacet_distribution = ggx_distribution(dot(NORMAL, halfway), roughness);
	float geometric_attenuation = 1.0 / (1.0 + light_mask + view_mask);
	SPECULAR_LIGHT += fresnel * microfacet_distribution * geometric_attenuation / (4.0 * dot_nv + 0.1) * ATTENUATION;

	// --- DIFFUSE ---
	const vec3 sss_modifier = vec3(0.9,1.15,0.85); // Subsurface scattering produces a 'greener' color.
	float sss_height = 1.0*max(0.0, wave_height + 2.5) * pow(max(dot(LIGHT, -VIEW), 0.0), 4.0) * pow(0.5 - 0.5 * dot(LIGHT, NORMAL), 3.0);
	float sss_near = 0.5*pow(dot_nv, 2.0);
	float lambertian = 0.5*dot_nl;
	DIFFUSE_LIGHT += mix((sss_height + sss_near) * sss_modifier / (1.0 + light_mask) + lambertian, foam_color.rgb, foam_factor) * (1.0 - fresnel) * ATTENUATION * LIGHT_COLOR;
}
