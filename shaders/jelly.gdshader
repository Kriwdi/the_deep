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
	// COLOR.a: 1 = gonads / radial canals (opaque, coloured), 0 = clear jelly.
	float rim = pow(1.0 - abs(dot(NORMAL, VIEW)), 2.5);
	vec3 c = tint.rgb * COLOR.rgb;
	float body = COLOR.a;
	ALBEDO = mix(vec3(0.75, 0.82, 0.9), c, 0.35 + body * 0.65) * 0.45;
	EMISSION = c * (0.05 + rim * 0.9 + body * 0.35);
	ALPHA = clamp(0.06 + rim * 0.55 + body * 0.5, 0.0, 0.85);
	ROUGHNESS = 0.2;
	SPECULAR = 0.8;
}
