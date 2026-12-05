shader_type spatial;

uniform vec4 albedo_color : source_color = vec4(1.0);
uniform sampler2D albedo_texture : source_color, filter_linear_mipmap, repeat_disable;

uniform float steps = 3.0;
uniform float step_smoothness : hint_range(0.0, 1.0, 0.05) = 0.0;
uniform vec4 shadow_tint : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float shadow_tint_amount : hint_range(0.0, 1.0, 0.1) = 0.4;
uniform float highlight : hint_range(0.0, 1.0, 0.05) = 0.0;

void fragment() {
	vec4 tex = texture(albedo_texture, UV);
	ALBEDO = tex.rgb * albedo_color.rgb * COLOR.rgb;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

void light() {
	float lit = clamp(dot(NORMAL, LIGHT), 0.0, 1.0) * ATTENUATION;

	float scaled = lit * steps;
	float band = floor(scaled);
	float soft = max(step_smoothness, 0.001);
	float edge = smoothstep(0.5 - soft, 0.5 + soft, scaled - band);
	lit = (band + edge) / steps;

	vec3 diffuse = lit * LIGHT_COLOR / PI;
	diffuse = shadow_tint.rgb * (1.0 - lit) * shadow_tint_amount + diffuse * lit;

	DIFFUSE_LIGHT += diffuse;
	SPECULAR_LIGHT += vec3(pow(lit, 50.0)) * highlight;
}
