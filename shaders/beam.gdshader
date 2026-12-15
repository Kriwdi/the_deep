shader_type spatial;
// A soft beam of light: additive, brightest where it is seen side-on and
// near its source, fading to nothing at its far end and at grazing angles.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 tint : source_color = vec4(0.3, 0.8, 0.75, 1.0);
uniform float strength = 0.08;
uniform bool flip = false;  // fade towards the mesh's bottom instead of its top

void fragment() {
	float along = clamp(flip ? 1.0 - UV.y : UV.y, 0.0, 1.0);
	float side = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float a = strength * (1.0 - along) * (1.0 - along) * pow(side, 1.5);
	ALBEDO = tint.rgb * a;
}
