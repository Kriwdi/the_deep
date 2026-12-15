shader_type spatial;
// Thin glowing outline around the object the diver is aiming at (an
// inverted hull drawn as a material overlay, so only that one object gets it).
render_mode unshaded, cull_front, depth_draw_never, fog_disabled, shadows_disabled;

uniform vec4 color : source_color = vec4(0.55, 0.95, 1.0, 0.9);
uniform float width = 0.012;

void vertex() {
	// Same width in metres whatever the node's scale.
	float s = length(MODEL_MATRIX[0].xyz);
	VERTEX += NORMAL * width / max(s, 0.001);
}

void fragment() {
	float pulse = 0.75 + 0.25 * sin(TIME * 4.0);
	ALBEDO = color.rgb * 1.6;
	ALPHA = color.a * pulse;
}
