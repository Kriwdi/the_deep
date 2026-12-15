shader_type spatial;
render_mode diffuse_burley;
// Pool tiles: a world-space grid of small glazed tiles with dark grout,
// slightly varied per tile, and animated caustics under the water line.

uniform vec4 tile_color : source_color = vec4(0.62, 0.84, 0.9, 1.0);
uniform vec4 grout_color : source_color = vec4(0.32, 0.4, 0.44, 1.0);
uniform float tile_size = 0.25;
uniform float grout = 0.06;
uniform float caustics = 1.0;
global uniform float caustic_strength;

varying vec3 wpos;
varying vec3 wnorm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnorm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

vec2 hash2(vec2 p) {
	p = vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)));
	return fract(sin(p) * 43758.5453);
}

float caustic_layer(vec2 uv, float t) {
	vec2 i = floor(uv);
	vec2 f = fract(uv);
	float d1 = 8.0;
	float d2 = 8.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 g = vec2(float(x), float(y));
			vec2 o = 0.5 + 0.4 * sin(t + 6.2831 * hash2(i + g));
			float d = length(g + o - f);
			if (d < d1) { d2 = d1; d1 = d; } else if (d < d2) { d2 = d; }
		}
	}
	return 1.0 - smoothstep(0.0, 0.16, d2 - d1);
}

void fragment() {
	vec3 n = abs(wnorm);
	vec2 uv = n.y > 0.5 ? wpos.xz : (n.x > n.z ? wpos.zy : wpos.xy);
	vec2 cell = uv / tile_size;
	vec2 f = fract(cell);
	vec2 id = floor(cell);
	float g = grout * 0.5;
	float edge = step(g, f.x) * step(f.x, 1.0 - g) * step(g, f.y) * step(f.y, 1.0 - g);
	float vary = hash2(id).x * 0.1 - 0.05;
	vec3 col = mix(grout_color.rgb, tile_color.rgb * (1.0 + vary), edge);
	ALBEDO = col;
	ROUGHNESS = mix(0.8, 0.12, edge);
	SPECULAR = 0.6;
	float depth = max(0.0, -wpos.y);
	float cs = caustic_strength * caustics * step(wpos.y, -0.2) * exp(-depth / 16.0) * (0.35 + 0.65 * n.y);
	if (cs > 0.002) {
		vec2 cuv = (n.y > 0.5 ? wpos.xz : uv) * 0.45;
		float t = TIME * 0.9;
		float c = caustic_layer(cuv, t) * 0.6 + caustic_layer(cuv * 1.37 + 3.1, t * 1.3 + 1.0) * 0.5;
		EMISSION = col * c * cs;
	}
}
