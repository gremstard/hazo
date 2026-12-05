global uniform float toon_steps;
global uniform float toon_step_smoothness;
global uniform vec4 toon_shadow_tint;
global uniform float toon_shadow_tint_amount;
global uniform vec4 toon_rim_color;
global uniform float toon_rim_amount;
global uniform float toon_rim_smoothness;

float toon_level(vec3 normal, vec3 light_dir, float attenuation) {
	float l = clamp(dot(normal, light_dir), 0.0, 1.0) * attenuation;
	float m = l * max(toon_steps, 1.0);
	float base = floor(m);

	float f = toon_step_smoothness <= 0.0001
			? step(0.5, m - base)
			: smoothstep(0.5 - toon_step_smoothness, 0.5 + toon_step_smoothness, m - base);
	return (base + f) / max(toon_steps, 1.0);
}

vec3 toon_diffuse(vec3 normal, vec3 light_dir, vec3 view, vec3 light_color,
		float attenuation, vec3 albedo, float brightness, float rim_blend) {
	float l = toon_level(normal, light_dir, attenuation);
	vec3 diffuse = vec3(l) * light_color * brightness;
	diffuse = toon_shadow_tint.rgb * (1.0 - l) * toon_shadow_tint_amount + diffuse;
	if (rim_blend > 0.0) {
		float rim = pow(1.0 - clamp(dot(normal, view), 0.0, 1.0), toon_rim_amount);
		rim = smoothstep(0.5 - toon_rim_smoothness * 0.5, 0.5 + toon_rim_smoothness * 0.5, rim);
		diffuse += toon_rim_color.rgb * rim * l * rim_blend;
	}
	return albedo * diffuse;
}
