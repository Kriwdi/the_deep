shader_type spatial;
// A soft round glow that always faces the camera (wisps, lamps seen far
// off): bright in the middle, fading smoothly to nothing at the edge.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;

uniform vec4 tint : source_color = vec4(0.55, 0.95, 0.8, 1.0);
uniform float strength = 1.0;
uniform float core = 0.18;   // size of the hot centre (fraction of the radius)

void vertex() {
	// Billboard: keep the quad's size, turn it to the camera.
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0, 0, 0), vec4(0, length(MODEL_MATRIX[1].xyz), 0, 0), vec4(0, 0, length(MODEL_MATRIX[2].xyz), 0), vec4(0, 0, 0, 1));
}

void fragment() {
	float d = length(UV * 2.0 - 1.0);
	float halo = pow(clamp(1.0 - d, 0.0, 1.0), 2.2);
	float hot = smoothstep(core, 0.0, d);
	ALBEDO = mix(tint.rgb, vec3(1.0), hot * 0.7);
	ALPHA = clamp(halo * 0.75 + hot, 0.0, 1.0) * strength;
}
