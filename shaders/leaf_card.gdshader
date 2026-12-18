shader_type spatial;
render_mode cull_disabled, skip_vertex_transform;

#include "res://shaders/toon_light.gdshaderinc"

uniform vec4 albedo_color : source_color = vec4(0.29, 0.38, 0.24, 1.0);
uniform sampler2D shape_atlas : hint_default_white, filter_linear_mipmap, repeat_disable;

uniform float alpha_cut : hint_range(0.0, 1.0, 0.01) = 0.28;

uniform float width_ratio = 1.4;
uniform float sway = 0.06;
uniform float brightness = 1.0;

varying vec3 v_out;

void vertex() {
	vec3 base_v = (MODELVIEW_MATRIX * vec4(CUSTOM0.xyz, 1.0)).xyz;
	vec3 out_v = normalize((MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float scale = length(MODELVIEW_MATRIX[0].xyz);
	float h = CUSTOM0.w * scale;

	vec2 up = out_v.xy;
	up = dot(up, up) > 1e-4 ? normalize(up) : vec2(0.0, 1.0);
	vec2 right = vec2(up.y, -up.x);
	float rise = 1.0 - UV.y;

	vec3 world = (INV_VIEW_MATRIX * vec4(base_v, 1.0)).xyz;
	float t = TIME * 1.3 + world.x * 0.35 + world.z * 0.27 + CUSTOM0.w * 7.0;
	vec2 sway_v = right * sin(t) * sway * h * rise * rise;
	vec3 p = base_v;
	p.xy += right * (UV.x - 0.5) * h * width_ratio + up * rise * h + sway_v;

	p.z += out_v.z * rise * h * 0.35;
	VERTEX = p;
	NORMAL = out_v;
	v_out = out_v;
}

void fragment() {
	int idx = int(UV2.x + 0.5);
	vec2 cell = vec2(float(idx % 2), float(idx / 2)) * 0.5;
	float a = texture(shape_atlas, cell + UV * 0.5).r;
	ALPHA = a;
	ALPHA_SCISSOR_THRESHOLD = alpha_cut;

	float shade = mix(0.78, 1.08, 1.0 - UV.y) * COLOR.r;
	ALBEDO = albedo_color.rgb * shade;

	NORMAL = normalize(v_out);
	AO = toon_prop_ambient;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

void light() {
	DIFFUSE_LIGHT += toon_diffuse_n(NORMAL, LIGHT, VIEW, LIGHT_COLOR, ATTENUATION,
			ALBEDO, brightness, 0.25, toon_prop_steps);
}
