shader_type spatial;
// Air bubble for particles: a camera-facing quad shaded as a small glass
// sphere (bright rim, clear middle, specular highlight from real lights).
// Bubbles above the local water line are hidden so they "pop" at the surface.
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

uniform vec4 tint : source_color = vec4(0.82, 0.93, 1.0, 1.0);
uniform float surface_y = 1000.0;
varying float world_y;

void vertex() {
	mat4 w = mat4(normalize(INV_VIEW_MATRIX[0]), normalize(INV_VIEW_MATRIX[1]),
			normalize(INV_VIEW_MATRIX[2]), MODEL_MATRIX[3]);
	float s = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * w * mat4(vec4(s, 0, 0, 0), vec4(0, s, 0, 0), vec4(0, 0, s, 0), vec4(0, 0, 0, 1));
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
	world_y = MODEL_MATRIX[3].y;
}

void fragment() {
	vec2 c = UV * 2.0 - 1.0;
	float r2 = dot(c, c);
	if (r2 > 1.0 || world_y > surface_y) {
		discard;
	}
	float z = sqrt(1.0 - r2);
	NORMAL = normalize(vec3(c.x, -c.y, z));
	float rim = pow(1.0 - z, 2.5);
	ALBEDO = tint.rgb;
	ROUGHNESS = 0.05;
	SPECULAR = 0.9;
	METALLIC = 0.0;
	// A small fake highlight keeps bubbles readable in dim water.
	float hl = smoothstep(0.25, 0.0, length(c - vec2(-0.35, -0.4)));
	EMISSION = tint.rgb * (rim * 0.12 + hl * 0.35);
	ALPHA = clamp(0.06 + rim * 0.75 + hl * 0.6, 0.0, 1.0);
}
