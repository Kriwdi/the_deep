shader_type spatial;
// The arrival buoy's sonar sweep: a shell of light that only glows at its
// rim, so it reads as a wave front rolling out rather than a solid wall.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;

uniform vec4 tint : source_color = vec4(0.3, 0.85, 1.0, 1.0);
uniform float strength = 1.0;

void fragment() {
	float rim = 1.0 - abs(dot(normalize(NORMAL), normalize(VIEW)));
	ALBEDO = tint.rgb;
	ALPHA = pow(rim, 4.0) * strength;
}
