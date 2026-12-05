#include "res://shaders/toon_light.gdshaderinc"

uniform vec4 albedo_color : source_color = vec4(1.0);

uniform sampler2D albedo_texture : source_color, filter_linear_mipmap, hint_default_white;
uniform bool use_vertex_color = false;
uniform float brightness : hint_range(0.0, 4.0, 0.05) = 1.0;

uniform float rim_blend : hint_range(0.0, 1.0, 0.05) = 0.3;

#ifdef TOON_CUTOUT

uniform float alpha_cut : hint_range(0.0, 1.0, 0.01) = 0.5;

uniform float alpha_mip_scale : hint_range(0.0, 1.0, 0.01) = 0.25;
#endif

#ifdef ORE_VEINS

#include "res://shaders/ore_veins.gdshaderinc"
varying vec3 v_world;
#endif

#ifdef CARVE

varying vec3 v_obj;

uniform int carve_mode = 0;

uniform vec3 notch_at = vec3(0.0);
uniform vec2 notch_dir = vec2(1.0, 0.0);
uniform float notch_depth = 0.0;
uniform float notch_r = 0.3;

uniform int keep = 0;

uniform vec4 dents[24];
uniform int dent_count = 0;
uniform vec3 inner_color : source_color = vec3(0.8, 0.65, 0.42);

bool carved(vec3 p) {
	if (keep == 1 && p.y > notch_at.y) return true;
	if (keep == 2 && p.y < notch_at.y) return true;
	if (carve_mode == 1 && notch_depth > 0.0) {

		float s = dot(p.xz - notch_at.xz, notch_dir) - (notch_r - notch_depth);
		if (s > 0.0 && abs(p.y - notch_at.y) < s * 0.6) return true;
	}
	if (carve_mode == 2) {
		for (int i = 0; i < dent_count; i++) {
			if (distance(p, dents[i].xyz) < dents[i].w) return true;
		}
	}
	return false;
}
#endif

#if defined(ORE_VEINS) || defined(CARVE)
void vertex() {
#ifdef ORE_VEINS
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
#endif
#ifdef CARVE
	v_obj = VERTEX;
#endif
}
#endif

void fragment() {
	vec4 t = texture(albedo_texture, UV);
	vec3 c = t.rgb * albedo_color.rgb;
#ifdef TOON_CUTOUT
	vec2 texel = UV * vec2(textureSize(albedo_texture, 0));
	float lod = max(0.0, 0.5 * log2(max(dot(dFdx(texel), dFdx(texel)),
			dot(dFdy(texel), dFdy(texel)))));
	ALPHA = t.a * albedo_color.a * (1.0 + lod * alpha_mip_scale);
	ALPHA_SCISSOR_THRESHOLD = alpha_cut;
#endif
	if (use_vertex_color) {
		c *= COLOR.rgb;
	}
#ifdef CARVE
	if (carved(v_obj)) {
		discard;
	}
	if (!FRONT_FACING) {

		c = inner_color;
	}
#endif
	ALBEDO = c;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
#ifdef ORE_VEINS
	float edge;
	int ore = ore_at(v_world, edge);

	float solid = smoothstep(0.0, 0.01, edge);
	if (ore == 1) {

		ALBEDO = mix(c, ORE_QUARTZ, solid);
		EMISSION = ORE_QUARTZ * 0.7 * solid;
	} else if (ore == 2) {

		float glint = pow(clamp(dot(NORMAL, VIEW), 0.0, 1.0), 6.0);
		ALBEDO = mix(c, ORE_PYRITE, solid);
		EMISSION = ORE_PYRITE * (0.12 + 0.45 * glint) * solid;
	}
#endif
}

void light() {
	DIFFUSE_LIGHT += toon_diffuse(NORMAL, LIGHT, VIEW, LIGHT_COLOR, ATTENUATION,
			ALBEDO, brightness, rim_blend);
}
