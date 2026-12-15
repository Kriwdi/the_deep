shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
// A soft volumetric-looking light beam on a cone: bright along its axis
// (where the view crosses the most "air"), fading at the silhouette and
// with distance from the lamp (UV.y runs along the cone).

uniform vec4 tint : source_color = vec4(1.0, 0.85, 0.6, 1.0);
uniform float strength = 0.0;

void fragment() {
	float core = pow(abs(dot(NORMAL, VIEW)), 5.0);
	float along = smoothstep(1.0, 0.0, UV.y);
	ALBEDO = tint.rgb * core * along * strength;
}
