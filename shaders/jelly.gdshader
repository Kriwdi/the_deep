shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_opaque, diffuse_burley;
// Translucent jellyfish: pulsing bell, glowing rim, faint inner pattern,
// trailing tentacles that wave (vertices below the bell, y < 0).

uniform vec4 tint : source_color = vec4(0.9, 0.5, 1.0, 1.0);
uniform float phase = 0.0;

void vertex() {
	float pulse = sin(TIME * 2.6 + phase);
	if (VERTEX.y >= -0.02) {
		float r = length(VERTEX.xz);
		VERTEX.xz *= 1.0 + pulse * 0.12 * smoothstep(0.0, 0.5, r);
		VERTEX.y *= 1.0 - pulse * 0.1;
	} else {
		float d = -VERTEX.y;
		VERTEX.x += sin(TIME * 1.7 + phase + d * 2.2 + VERTEX.z * 4.0) * 0.08 * d;
		VERTEX.z += cos(TIME * 1.3 + phase + d * 1.8 + VERTEX.x * 4.0) * 0.08 * d;
		VERTEX.xz *= 1.0 - pulse * 0.08;
	}
}

void fragment() {
	float rim = pow(1.0 - abs(dot(NORMAL, VIEW)), 2.0);
	vec3 c = tint.rgb * COLOR.rgb;
	ALBEDO = c * 0.5;
	EMISSION = c * (0.25 + rim * 1.6) * (0.8 + 0.2 * COLOR.a);
	ALPHA = clamp(0.18 + rim * 0.6 + COLOR.a * 0.25, 0.0, 0.92);
	ROUGHNESS = 0.2;
	SPECULAR = 0.8;
}
