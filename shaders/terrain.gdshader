shader_type spatial;

#include "res://shaders/toon_light.gdshaderinc"
#include "res://shaders/snow_layer.gdshaderinc"
#include "res://shaders/ore_veins.gdshaderinc"
#include "res://shaders/soil.gdshaderinc"

group_uniforms Biomes;

uniform sampler2D biome_map : filter_linear, repeat_disable;

uniform vec2 map_extent = vec2(2360.0, 1660.0);

uniform vec4 grass_tint : source_color = vec4(0.33, 0.50, 0.17, 1.0);
uniform vec4 dry_grass_tint : source_color = vec4(0.70, 0.66, 0.31, 1.0);
uniform vec4 sand_tint : source_color = vec4(0.80, 0.73, 0.52, 1.0);
uniform vec4 desert_tint : source_color = vec4(0.83, 0.68, 0.40, 1.0);
uniform vec4 rock_tint : source_color = vec4(0.44, 0.43, 0.44, 1.0);
uniform vec4 seabed_tint : source_color = vec4(0.62, 0.58, 0.45, 1.0);

uniform vec4 road_tint : source_color = vec4(0.47, 0.46, 0.45, 1.0);
uniform sampler2D road_map : filter_linear, repeat_disable, hint_default_transparent;

uniform sampler2D floor_map : filter_nearest, repeat_disable;

uniform sampler2D climate_map : filter_linear, repeat_disable;
uniform vec4 ice_tint : source_color = vec4(0.70, 0.85, 0.93, 1.0);
uniform vec4 ice_deep_tint : source_color = vec4(0.42, 0.62, 0.76, 1.0);

uniform float ice_glint_strength : hint_range(0.0, 8.0, 0.05) = 1.6;
uniform float ice_roughness : hint_range(0.05, 1.0, 0.01) = 0.28;

uniform float ice_ripple : hint_range(0.0, 1.0, 0.01) = 0.06;

group_uniforms Ground_Texture;
uniform sampler2D ground_texture : source_color, filter_linear_mipmap, repeat_enable;

uniform float texture_scale = 0.02;
uniform float texture_detail : hint_range(0.0, 1.0, 0.05) = 0.14;

group_uniforms Overrides;
uniform float sea_level = 0.0;

uniform float rock_slope_start : hint_range(0.0, 90.0, 1.0) = 30.0;
uniform float rock_slope_end : hint_range(0.0, 90.0, 1.0) = 62.0;

uniform float shore_height = 2.2;

group_uniforms Shader_Light;
uniform float brightness : hint_range(0.0, 4.0, 0.05) = 1.0;

varying vec3 world_pos;
varying vec3 world_normal;
varying float v_snow;
varying float v_packed;

varying float v_under;

varying float v_sub;

const float UNDERGROUND_INDEX = 14.0;

vec4 decode_8bit_vec4(float v) {
	uint i = floatBitsToUint(v);
	return vec4(float(i & 0xffu), float((i >> 8u) & 0xffu),
			float((i >> 16u) & 0xffu), float((i >> 24u) & 0xffu));
}

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);

	vec4 idx = decode_8bit_vec4(CUSTOM1.x);
	vec4 wts = decode_8bit_vec4(CUSTOM1.y);
	vec4 is_under = vec4(equal(idx, vec4(UNDERGROUND_INDEX)));
	v_under = dot(is_under, wts) / max(dot(wts, vec4(1.0)), 0.0001);
	vec4 is_sub = vec4(equal(idx, vec4(SUBSOIL_INDEX)));
	v_sub = dot(is_sub, wts) / max(dot(wts, vec4(1.0)), 0.0001);

	float cover = snow_cover(wp, wn, climate_map, map_extent)
			* clamp(1.0 - v_under - v_sub, 0.0, 1.0);
	vec3 tr = snow_trample(wp.xz);
	float lift = snow_lift(wp, cover, tr.x);
	VERTEX.y += lift / max(length(MODEL_MATRIX[1].xyz), 0.0001);
	VERTEX.xz += tr.yz * (1.0 - tr.x) * cover / max(length(MODEL_MATRIX[0].xyz), 0.0001);

	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = wn;
	v_snow = cover;
	v_packed = 1.0 - tr.x;
}

varying float v_ice;

varying float v_ice_clear;

void fragment() {
	vec3 n = normalize(world_normal);

	vec2 uv = world_pos.xz / (map_extent * 2.0) + 0.5;
	vec4 w = texture(biome_map, clamp(uv, vec2(0.0), vec2(1.0)));
	float total = max(w.r + w.g + w.b + w.a, 0.0001);
	w /= total;

	float n_soil = soil_patch(world_pos.xz);
	float w_soil = soil_fade_of(n_soil, soil_patch(world_pos.xz + vec2(SOIL_STEP, 0.0)),
			soil_patch(world_pos.xz + vec2(0.0, SOIL_STEP)));
	float speckle = texture(ground_texture, world_pos.xz * 0.35).r;
	vec3 gravel = SOIL_GRAVEL * (0.82 + speckle * 0.36);
	float n_coast = soil_coast_patch(world_pos.xz);
	float w_coast = soil_fade_of(n_coast, soil_coast_patch(world_pos.xz + vec2(SOIL_STEP, 0.0)),
			soil_coast_patch(world_pos.xz + vec2(0.0, SOIL_STEP)));
	vec3 coast = mix(SOIL_DIRT, gravel, soil_blend(SOIL_COAST_DIRT_BELOW, n_coast, w_coast));
	coast = mix(coast, sand_tint.rgb, soil_blend(SOIL_COAST_SAND_ABOVE, n_coast, w_coast));
	vec3 grassy = mix(grass_tint.rgb, SOIL_DIRT, soil_blend(SOIL_GRASS_DIRT_ABOVE, n_soil, w_soil));
	vec3 mount = mix(rock_tint.rgb, SOIL_DIRT, soil_blend(SOIL_MOUNT_SOIL_ABOVE, n_soil, w_soil));
	mount = mix(mount, grass_tint.rgb, soil_blend(SOIL_MOUNT_GRASS_ABOVE, n_soil, w_soil));
	vec3 col = grassy * w.r
			+ coast * w.g
			+ desert_tint.rgb * w.b
			+ mount * w.a;

	float coastal_grass = w.g * smoothstep(shore_height, shore_height + 6.0, world_pos.y - sea_level);
	col = mix(col, dry_grass_tint.rgb, coastal_grass * 0.55);

	float submerged = 1.0 - smoothstep(sea_level - 0.5, sea_level + shore_height, world_pos.y);
	col = mix(col, seabed_tint.rgb, submerged);

	vec4 road_px = texture(road_map, clamp(uv, vec2(0.0), vec2(1.0)));

	float slope = degrees(acos(clamp(n.y, 0.0, 1.0)));
	col = mix(col, rock_tint.rgb, smoothstep(rock_slope_start, rock_slope_end, slope) * (1.0 - road_px.g));

	vec3 sub_col = SOIL_DIRT * (w.r + w.g) + desert_tint.rgb * 0.92 * w.b + rock_tint.rgb * w.a;

	col = mix(col, sub_col, v_sub * (1.0 - smoothstep(0.02, 0.2, road_px.r)));
	col = mix(col, mix(rock_tint.rgb * 0.8, SOIL_TERRACOTTA, w.b), v_under);

	float road = smoothstep(0.433, 0.567, road_px.r);
	col = mix(col, road_tint.rgb * (0.88 + speckle * 0.24), road);

	int floor_count = int(texelFetch(floor_map, ivec2(4, 2), 0).r);
	for (int i = 0; i < floor_count; i++) {
		vec4 fr = texelFetch(floor_map, ivec2(i, 0), 0);
		vec4 ft = texelFetch(floor_map, ivec2(i, 1), 0);
		vec2 fd = world_pos.xz - fr.xy;
		vec2 fl = vec2(fd.x * ft.x + fd.y * ft.y, -fd.x * ft.y + fd.y * ft.x);
		vec2 fe = fr.zw - abs(fl);
		float edge = min(fe.x, fe.y);
		float fm = clamp(edge / max(fwidth(edge), 0.001) + 0.5, 0.0, 1.0)
				* (1.0 - smoothstep(1.0, 1.6, abs(world_pos.y - ft.w))) * (1.0 - v_under);
		col = mix(col, texelFetch(floor_map, ivec2(clamp(int(ft.z), 0, 3), 2), 0).rgb * (0.88 + speckle * 0.24), fm);
	}

	float ice = texture(climate_map, clamp(uv, vec2(0.0), vec2(1.0))).g * (1.0 - v_under);
	vec3 ice_col = mix(ice_deep_tint.rgb, ice_tint.rgb,
			smoothstep(0.3, 0.7, texture(ground_texture, world_pos.xz * texture_scale * 3.0).r));
	col = mix(col, ice_col, ice);
	v_ice = ice;
	v_ice_clear = 0.0;
	if (ice > 0.001) {

		float frost = texture(snow_noise, world_pos.xz * 0.011).r;
		v_ice_clear = smoothstep(0.38, 0.55, frost);

		float e = 1.5;
		float r0 = texture(snow_noise, world_pos.xz * 0.03).r;
		float rx = texture(snow_noise, (world_pos.xz + vec2(e, 0.0)) * 0.03).r;
		float rz = texture(snow_noise, (world_pos.xz + vec2(0.0, e)) * 0.03).r;
		vec3 iwn = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
		iwn = normalize(iwn - vec3(rx - r0, 0.0, rz - r0) / e * ice_ripple * 6.0 * ice);
		NORMAL = normalize((VIEW_MATRIX * vec4(iwn, 0.0)).xyz);
	}

	if (v_snow > 0.001) {
		float sparkle = texture(snow_noise, world_pos.xz * 0.9).r;
		vec3 snow_col = mix(snow_color.rgb, packed_color.rgb, v_packed)
				* (0.96 + sparkle * 0.08);
		col = mix(col, debug_snow ? vec3(1.0, 0.0, 1.0) : snow_col, smoothstep(0.0, 0.35, v_snow));

		float texel = trample_size / float(textureSize(trample_map, 0).x);
		float hl = snow_print_height(world_pos.xz - vec2(texel, 0.0));
		float hr = snow_print_height(world_pos.xz + vec2(texel, 0.0));
		float hd = snow_print_height(world_pos.xz - vec2(0.0, texel));
		float hu = snow_print_height(world_pos.xz + vec2(0.0, texel));
		vec3 wn = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
		wn = normalize(wn + vec3(hl - hr, 0.0, hd - hu) / (2.0 * texel) * v_snow);
		NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
	}

	float luma = dot(texture(ground_texture, world_pos.xz * texture_scale).rgb,
			vec3(0.299, 0.587, 0.114));
	ALBEDO = col * mix(1.0, luma * 2.0, texture_detail);
	SPECULAR = 0.0;
}

void light() {

	DIFFUSE_LIGHT += toon_diffuse(NORMAL, LIGHT, VIEW, LIGHT_COLOR, ATTENUATION,
			ALBEDO, brightness, max(v_ice * 0.6, v_snow * 0.25));

	float clear = v_ice * v_ice_clear;
	if (clear > 0.001) {
		float lit = step(0.05, dot(NORMAL, LIGHT) * ATTENUATION);
		float gloss = exp2(6.0 * (1.0 - ice_roughness) + 1.0);
		float lobe = pow(max(dot(NORMAL, normalize(LIGHT + VIEW)), 0.0), gloss);
		SPECULAR_LIGHT += LIGHT_COLOR * step(0.5, lobe) * lit * clear * ice_glint_strength;
	}
}
