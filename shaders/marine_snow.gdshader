shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 color : source_color = vec4(0.7, 0.85, 0.9, 1.0);

void vertex() {
	// Billboard each particle.
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

void fragment() {
	float d = length(UV - vec2(0.5));
	float a = smoothstep(0.5, 0.0, d);
	float far = 1.0 - smoothstep(6.0, 22.0, length(VERTEX));
	ALBEDO = color.rgb * a * far * 0.35 * COLOR.a;
}
