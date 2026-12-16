shader_type spatial;
// The arrival buoy's sonar sweep: a thin bright ring rolling out flat over
// the floor (drawn on a plane, seen through rock like a sonar return).
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, depth_test_disabled, fog_disabled, shadows_disabled;

uniform vec4 tint : source_color = vec4(0.3, 0.85, 1.0, 1.0);
uniform float strength = 1.0;
uniform float width = 0.03;

void fragment() {
	float d = length(UV * 2.0 - 1.0);
	float front = smoothstep(1.0 - width, 1.0 - width * 0.3, d) * (1.0 - smoothstep(0.985, 1.0, d));
	float wake = smoothstep(0.55, 0.98, d) * 0.12;
	ALBEDO = tint.rgb;
	ALPHA = (front + wake) * (1.0 - step(1.0, d)) * strength;
}
