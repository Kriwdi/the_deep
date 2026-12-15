shader_type spatial;
// The sonar ping: an expanding shell that only glows at its rim, so it
// reads as a ring sweeping through the water, also seen from inside.
render_mode unshaded, cull_disabled, depth_draw_never, blend_add, fog_disabled, shadows_disabled;

uniform vec4 color : source_color = vec4(0.3, 0.85, 1.0, 1.0);
uniform float strength = 1.0;

void fragment() {
	float rim = 1.0 - abs(dot(normalize(NORMAL), normalize(VIEW)));
	ALBEDO = color.rgb * pow(rim, 6.0) * strength * 1.5;
}
