shader_type spatial;
// Soft billboard puff of stirred-up silt. Particle COLOR tints it and its
// alpha fades it; `veil` (0..1) fades the whole cloud when it settles.
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled, unshaded;

uniform vec4 tint : source_color = vec4(0.07, 0.09, 0.08, 1.0);
uniform float veil = 1.0;
uniform sampler2D depth_tex : hint_depth_texture, filter_linear;

void vertex() {
	mat4 w = mat4(normalize(INV_VIEW_MATRIX[0]), normalize(INV_VIEW_MATRIX[1]),
			normalize(INV_VIEW_MATRIX[2]), MODEL_MATRIX[3]);
	float s = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * w * mat4(vec4(s, 0, 0, 0), vec4(0, s, 0, 0), vec4(0, 0, s, 0), vec4(0, 0, 0, 1));
}

void fragment() {
	vec2 c = UV * 2.0 - 1.0;
	float r = length(c);
	float puff = smoothstep(1.0, 0.0, r);
	puff *= puff;
	// Fade where the puff cuts into the ground or walls.
	float d = texture(depth_tex, SCREEN_UV).r;
	vec4 vp = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, d, 1.0);
	float scene_z = -vp.z / vp.w;
	float soft = clamp((scene_z - (-VERTEX.z)) / 2.5, 0.0, 1.0);
	// Fade close to the camera so swimming through it is not a wall.
	float near = smoothstep(0.5, 4.0, -VERTEX.z);
	ALBEDO = tint.rgb * COLOR.rgb;
	ALPHA = puff * COLOR.a * veil * soft * near * 0.85;
}
