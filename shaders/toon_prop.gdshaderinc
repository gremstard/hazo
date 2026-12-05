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
	ALBEDO = c;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

void light() {
	DIFFUSE_LIGHT += toon_diffuse(NORMAL, LIGHT, VIEW, LIGHT_COLOR, ATTENUATION,
			ALBEDO, brightness, rim_blend);
}
