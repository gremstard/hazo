shader_type spatial;
render_mode unshaded, blend_add, cull_back, depth_draw_never, shadows_disabled;

uniform float strength : hint_range(0.0, 1.0) = 1.0;
uniform float pulse_speed = 4.0;

void fragment() {
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	float breathe = 0.5 + 0.5 * sin(TIME * pulse_speed);
	ALBEDO = vec3(1.0, 0.96, 0.85);
	ALPHA = ((0.10 + 0.08 * breathe) + rim * 0.45) * strength;
}
