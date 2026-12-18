#include "res://shaders/toon_light.gdshaderinc"

uniform vec4 albedo_color : source_color = vec4(1.0);

uniform sampler2D albedo_texture : source_color, filter_linear_mipmap, repeat_enable, hint_default_white;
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

#ifdef TOON_PAINT

uniform float paint_scale : hint_range(0.25, 16.0, 0.25) = 2.0;
#endif

#ifdef ORE_VEINS
void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
#endif

void fragment() {
#ifdef TOON_PAINT

	vec3 wpos = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 wn = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 bw = pow(abs(wn), vec3(4.0));
	bw /= max(bw.x + bw.y + bw.z, 0.0001);
	vec3 q = wpos / paint_scale;
	vec4 t = texture(albedo_texture, q.zy) * bw.x + texture(albedo_texture, q.xz) * bw.y
			+ texture(albedo_texture, q.xy) * bw.z;
#else
	vec4 t = texture(albedo_texture, UV);
#endif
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
	ALBEDO = c;

	AO = toon_prop_ambient;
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
		EMISSION = ORE_PYRITE * (0.14 + 0.5 * glint) * solid;
	}
#endif
}

void light() {
	DIFFUSE_LIGHT += toon_diffuse_n(NORMAL, LIGHT, VIEW, LIGHT_COLOR, ATTENUATION,
			ALBEDO, brightness, rim_blend, toon_prop_steps);
}
