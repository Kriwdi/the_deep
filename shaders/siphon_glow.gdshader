shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, fog_disabled;
// Glowing siphonophore string: vertex colour, with waves of light running
// down from the bell (VERTEX.y is 0 at the top, -span at the bottom).

uniform float span = 10.0;
uniform float phase = 0.0;
uniform float strength = 0.6;

varying float v_wave;

void vertex() {
	float t = -VERTEX.y / max(span, 0.1);
	float w = sin(t * 9.0 - TIME * 1.6 + phase * 6.28);
	v_wave = 0.35 + 0.65 * smoothstep(0.2, 1.0, w);
	// The lower string trails and sways a little more.
	VERTEX.x += sin(TIME * 0.5 + t * 3.0 + phase) * 0.25 * t;
}

void fragment() {
	ALBEDO = COLOR.rgb * strength * v_wave;
}
