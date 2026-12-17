shader_type spatial;
// Lantern coral (Lantern Gardens): vertex-coloured growth whose bulbs
// (vertex alpha 1) glow, with slow waves of light rolling through the
// garden in world space, so whole groves pulse together.
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

uniform float glow = 2.2;
uniform float wave_speed = 0.9;
uniform float wave_scale = 0.07;
uniform float flash = 0.0;  // extra light, driven by a script (flash anemones)

varying float v_wave;
varying float v_mask;

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float w = sin(TIME * wave_speed - (wp.x * 0.8 + wp.z) * wave_scale + wp.y * 0.05);
	v_wave = 0.35 + 0.65 * smoothstep(-0.6, 1.0, w);
	v_mask = COLOR.a;
	// A slow sway, stronger up the stalk.
	float sway = sin(TIME * 0.6 + wp.x * 0.3 + wp.z * 0.2) * 0.04 * max(VERTEX.y, 0.0);
	VERTEX.x += sway;
	VERTEX.z += sway * 0.6;
}

void fragment() {
	ALBEDO = COLOR.rgb * mix(0.55, 0.25, v_mask);
	ROUGHNESS = mix(0.8, 0.35, v_mask);
	float rim = 1.0 - abs(dot(NORMAL, VIEW));
	EMISSION = COLOR.rgb * v_mask * (glow * v_wave + flash) + COLOR.rgb * rim * v_mask * 0.6;
}
