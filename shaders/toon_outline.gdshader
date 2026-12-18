shader_type spatial;
render_mode unshaded, cull_front, depth_draw_opaque, shadows_disabled, fog_disabled;

uniform vec4 outline_color : source_color = vec4(0.07, 0.05, 0.06, 1.0);
uniform float outline_px = 2.5;
uniform float outline_max = 0.05;
uniform float fade_from = 35.0;
uniform float fade_to = 60.0;

void vertex() {
	vec4 view = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec3 n = normalize((MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec4 clip = PROJECTION_MATRIX * view;

	if (PROJECTION_MATRIX[3][3] == 0.0) {
		float dist = -view.z;

		vec2 dir = (PROJECTION_MATRIX * vec4(n, 0.0)).xy;
		if (dot(dir, dir) > 1e-10) {
			dir = normalize(dir);
		}
		float per_px = 2.0 * dist / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
		float px = min(outline_px, outline_max / max(per_px, 1e-6));
		px *= 1.0 - smoothstep(fade_from, fade_to, dist);
		clip.xy += dir * px * 2.0 / VIEWPORT_SIZE * clip.w;
	}
	POSITION = clip;
}

void fragment() {
	ALBEDO = outline_color.rgb;
}
