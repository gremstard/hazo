group_uniforms Snow;
uniform float snow_depth : hint_range(0.0, 2.0, 0.01) = 0.45;
uniform float snow_inner_offset : hint_range(0.0, 1.0, 0.01) = 0.10;
uniform sampler2D snow_noise : filter_linear, repeat_enable;
uniform float noise_factor : hint_range(0.0, 1.0, 0.01) = 0.12;
uniform float noise_scale = 0.045;

uniform float snow_slope_start : hint_range(0.0, 90.0, 1.0) = 32.0;
uniform float snow_slope_end : hint_range(0.0, 90.0, 1.0) = 50.0;
uniform vec4 snow_color : source_color = vec4(0.93, 0.95, 0.98, 1.0);

uniform vec4 packed_color : source_color = vec4(0.78, 0.83, 0.90, 1.0);

group_uniforms Snow_Trample;
uniform sampler2D trample_map : filter_linear, repeat_disable, hint_default_white;
uniform vec2 trample_origin = vec2(-32.0, -32.0);
uniform float trample_size = 64.0;

uniform float push_distance = 0.12;

uniform bool debug_snow = false;

float snow_cover(vec3 wp, vec3 wn, sampler2D climate, vec2 extent) {
	vec2 uv = clamp(wp.xz / (extent * 2.0) + 0.5, vec2(0.0), vec2(1.0));
	float cover = textureLod(climate, uv, 0.0).r;
	float slope = degrees(acos(clamp(wn.y, -1.0, 1.0)));
	cover *= 1.0 - smoothstep(snow_slope_start, snow_slope_end, slope);
	return debug_snow ? 1.0 : cover;
}

vec3 snow_trample(vec2 xz) {
	vec2 tuv = (xz - trample_origin) / trample_size;
	if (tuv.x < 0.0 || tuv.y < 0.0 || tuv.x > 1.0 || tuv.y > 1.0) {
		return vec3(1.0, 0.0, 0.0);
	}
	vec4 tr = textureLod(trample_map, tuv, 0.0);
	return vec3(tr.a, (tr.gb - 0.5) * 2.0 * push_distance);
}

float snow_lift(vec3 wp, float cover, float compression) {
	if (cover < 0.02) {
		return 0.0;
	}
	float drift = textureLod(snow_noise, wp.xz * noise_scale, 0.0).r;
	return cover * snow_depth * compression + drift * noise_factor * cover
			- snow_inner_offset * (1.0 - cover);
}

float snow_print_height(vec2 xz) {
	return snow_trample(xz).x * snow_depth;
}
