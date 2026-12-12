shader_type spatial;
render_mode cull_disabled;

uniform vec4 color : source_color = vec4(0.25, 0.6, 0.25, 1.0);

void vertex() {
	float h = VERTEX.y + 3.0; // mesh is 6 m tall, centred
	vec3 wp = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	VERTEX.x += sin(TIME * 1.2 + wp.x * 0.3 + wp.z * 0.2) * h * h * 0.025;
	VERTEX.z += cos(TIME * 0.9 + wp.z * 0.3) * h * h * 0.018;
}

void fragment() {
	ALBEDO = color.rgb * (0.7 + 0.3 * UV.y);
	ROUGHNESS = 0.9;
}
