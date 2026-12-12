shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Soft additive sun shaft hanging from the sea surface.

uniform vec4 color : source_color = vec4(0.55, 0.9, 1.0, 1.0);
uniform float strength = 0.18;
uniform float phase = 0.0;
global uniform float day_light;
global uniform float caustic_strength;

void fragment() {
	float edge = pow(abs(dot(NORMAL, VIEW)), 5.0);
	float along = clamp(UV.y, 0.0, 1.0);
	float fade = (1.0 - along) * (1.0 - along) * smoothstep(0.0, 0.08, along);
	float near = smoothstep(2.0, 12.0, length(VERTEX));
	float flicker = 0.75 + 0.25 * sin(TIME * 0.7 + phase) * sin(TIME * 0.43 + phase * 2.1);
	ALBEDO = color.rgb * edge * fade * near * flicker * strength * caustic_strength;
}
