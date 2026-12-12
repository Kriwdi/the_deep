shader_type spatial;
render_mode cull_disabled, depth_draw_always, specular_schlick_ggx;
// Sea surface: gentle waves; from below it glows like the bright ceiling of
// the sea (Snell's window).

uniform vec4 top_color : source_color = vec4(0.03, 0.3, 0.42, 0.9);
uniform vec4 under_color : source_color = vec4(0.55, 0.85, 0.92, 0.88);
uniform float wave = 1.0;
global uniform float day_light;

float wave_h(vec2 p, float t) {
	return sin(p.x * 0.35 + t * 1.1) * 0.12 + sin(p.y * 0.27 - t * 0.8) * 0.1
			+ sin((p.x + p.y) * 0.9 + t * 2.0) * 0.035 + sin((p.x - p.y * 1.3) * 1.7 - t * 2.6) * 0.015;
}

void vertex() {
	vec2 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	float e = 0.2;
	float h = wave_h(w, TIME) * wave;
	float hx = wave_h(w + vec2(e, 0.0), TIME) * wave;
	float hz = wave_h(w + vec2(0.0, e), TIME) * wave;
	VERTEX.y += h;
	NORMAL = normalize(vec3(h - hx, e, h - hz));
}

void fragment() {
	float facing = abs(dot(NORMAL, VIEW));
	if (FRONT_FACING) {
		float fres = pow(1.0 - facing, 4.0);
		ALBEDO = top_color.rgb;
		ALPHA = mix(top_color.a, 1.0, fres);
		ROUGHNESS = 0.04;
		SPECULAR = 0.9;
		METALLIC = 0.1;
	} else {
		float window = smoothstep(0.55, 0.92, facing);
		// Far away the underside dissolves into the murk instead of reading as a slab.
		float near = 1.0 - smoothstep(18.0, 55.0, length(VERTEX));
		ALBEDO = under_color.rgb * 0.3;
		EMISSION = under_color.rgb * (0.25 + 1.1 * window) * day_light * near;
		ALPHA = mix(under_color.a, 0.7, window) * near;
		ROUGHNESS = 0.2;
	}
}
