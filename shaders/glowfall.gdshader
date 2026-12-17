shader_type spatial;
// A glowfall curtain (Lantern Gardens): a hanging veil of stinging
// luminous threads. Additive, two-sided, rippling; brightest in thin
// vertical streaks that drift down it.
render_mode unshaded, cull_disabled, depth_draw_never, blend_add, fog_disabled, shadows_disabled;

uniform vec4 color : source_color = vec4(0.4, 1.0, 0.8, 1.0);
uniform float strength = 1.0;

void vertex() {
	float t = TIME;
	VERTEX.z += sin(UV.x * 9.0 + t * 1.3) * 0.35 * (1.0 - UV.y * 0.6) + sin(UV.y * 5.0 + t * 0.7) * 0.25;
	VERTEX.x += sin(UV.y * 3.0 + t * 0.5) * 0.2;
}

void fragment() {
	float streak = pow(0.5 + 0.5 * sin(UV.x * 70.0 + sin(UV.x * 13.0) * 3.0), 6.0);
	float drip = 0.5 + 0.5 * sin(UV.y * 22.0 + TIME * 2.2 + UV.x * 40.0);
	float edge = smoothstep(0.0, 0.2, UV.x) * smoothstep(1.0, 0.8, UV.x);
	// Ragged, soft top and bottom: threads of different lengths.
	float top = 0.3 + 0.15 * sin(UV.x * 17.0) + 0.1 * sin(UV.x * 41.0 + 2.0);
	float bottom = 0.6 + 0.18 * sin(UV.x * 11.0 + 1.0) + 0.1 * sin(UV.x * 53.0);
	float fade = smoothstep(0.0, top, UV.y) * smoothstep(1.0, bottom, UV.y);
	float a = (streak * (0.55 + 0.45 * drip) + 0.06) * edge * fade * strength;
	ALBEDO = color.rgb * a;
}
