shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Light pouring up out of an opened crate: soft at the edges, strongest at
// the mouth, gone towards the top and with distance.

uniform vec4 color : source_color = vec4(1.0, 0.8, 0.4, 1.0);
uniform float energy = 0.0;

void fragment() {
	float edge = pow(abs(dot(NORMAL, VIEW)), 2.5);
	float up = 1.0 - clamp(UV.y, 0.0, 1.0);   // 0 at the mouth, 1 at the top
	float along = pow(1.0 - up, 2.2) * smoothstep(0.0, 0.06, 1.0 - up);
	float dist = length(VERTEX);
	float far_fade = 1.0 - smoothstep(10.0, 30.0, dist);
	float shimmer = 0.85 + 0.15 * sin(TIME * 2.3 + UV.x * 18.0) * sin(TIME * 1.1 - UV.y * 6.0);
	ALBEDO = color.rgb * edge * along * far_fade * shimmer * energy;
}
