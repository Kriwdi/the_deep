shader_type spatial;
render_mode blend_add, cull_back, depth_draw_never, unshaded, fog_disabled;
// A fallen diver's spirit (a mermaid): translucent, glowing at the rim,
// with a slow dolphin kick down the tail and drifting hair.
// Model space: head towards -Z, tail towards +Z, up is +Y. COLOR.a marks
// how much a vertex bends with the tail (0 = torso, 1 = fluke tip); COLOR.r
// is 1 on hair strands.

uniform vec4 tint : source_color = vec4(0.5, 0.9, 1.0, 1.0);
uniform float strength = 1.0;
uniform float phase = 0.0;
uniform float kick = 1.0;  // faster when the spirit moves

void vertex() {
	float t = TIME * (1.4 + kick * 0.9) + phase;
	float bend = COLOR.a;
	// Wave travels from the hips to the fluke, growing towards the tip.
	VERTEX.y += sin(t - VERTEX.z * 2.6) * 0.16 * bend * bend;
	VERTEX.y += sin(t * 0.5) * 0.04;  // the whole body bobs a little
	if (COLOR.r > 0.5) {
		float d = max(0.0, VERTEX.z + 0.9);
		VERTEX.x += sin(TIME * 1.3 + phase + VERTEX.y * 5.0) * 0.05 * d;
		VERTEX.y += cos(TIME * 1.1 + phase + VERTEX.z * 4.0) * 0.04 * d;
	}
}

void fragment() {
	float rim = pow(1.0 - abs(dot(NORMAL, VIEW)), 2.2);
	float shimmer = 0.85 + 0.15 * sin(TIME * 3.0 + phase + UV.y * 30.0);
	vec3 c = tint.rgb * (0.08 + rim * 1.15) * shimmer;
	c += vec3(0.7, 0.9, 1.0) * pow(rim, 5.0) * 0.6;
	ALBEDO = c * strength;
}
