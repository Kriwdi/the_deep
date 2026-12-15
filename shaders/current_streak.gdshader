shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
// A thin, soft streak of moving water: brightest in the middle, tapering
// to nothing at both ends and at the edges. Faded in and out over the
// particle's life through its vertex colour (COLOR.a).

uniform vec4 tint : source_color = vec4(0.75, 0.9, 1.0, 1.0);
uniform float strength = 0.35;

void fragment() {
	float along = sin(UV.y * PI);
	float across = 1.0 - abs(UV.x * 2.0 - 1.0);
	float a = pow(along, 1.5) * pow(across, 2.0) * COLOR.a;
	// Fade out close to the camera so streaks never smear over the view.
	a *= smoothstep(0.6, 2.5, -VERTEX.z);
	ALBEDO = tint.rgb * a * strength;
	ALPHA = a;
}
