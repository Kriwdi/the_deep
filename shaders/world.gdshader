shader_type spatial;
render_mode diffuse_burley, cull_disabled;
// Shared opaque surface shader: procedural surface detail with bump mapping,
// sand ripples, rock strata and animated caustics under the sea surface.

uniform vec4 albedo : source_color = vec4(1.0);
uniform bool use_vertex_color = false;
uniform float detail = 0.6;
uniform float bump = 0.6;
uniform float ripples = 0.0;
uniform float roughness = 0.9;
global uniform float caustic_strength;

varying vec3 wpos;
varying vec3 wnorm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnorm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

float hash3(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float vnoise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash3(i), hash3(i + vec3(1, 0, 0)), f.x),
			mix(hash3(i + vec3(0, 1, 0)), hash3(i + vec3(1, 1, 0)), f.x), f.y),
			mix(mix(hash3(i + vec3(0, 0, 1)), hash3(i + vec3(1, 0, 1)), f.x),
			mix(hash3(i + vec3(0, 1, 1)), hash3(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

float fbm(vec3 p) {
	float a = 0.5;
	float s = 0.0;
	for (int i = 0; i < 4; i++) {
		s += a * vnoise(p);
		p = p * 2.03 + vec3(1.7, 9.2, 3.1);
		a *= 0.5;
	}
	return s;
}

vec2 hash2(vec2 p) {
	p = vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)));
	return fract(sin(p) * 43758.5453);
}

// Animated Voronoi edges: bright where two cells meet.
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
	vec3 base = albedo.rgb;
	if (use_vertex_color) {
		base *= COLOR.rgb;
	}
	float up = clamp(wnorm.y, 0.0, 1.0);
	float n = fbm(wpos * 1.1);
	float n2 = fbm(wpos * 5.0 + 11.0);
	float h = (n * 0.7 + n2 * 0.3) * detail;
	float rip = 0.0;
	if (ripples > 0.0) {
		float warp = fbm(wpos * 0.35) * 7.0;
		rip = sin(dot(wpos.xz, vec2(0.8, 0.55)) * 4.5 + warp) * smoothstep(0.78, 0.97, up) * ripples;
		h += rip * 0.45;
	}
	float strata = sin(wpos.y * 3.2 + n * 5.0) * (1.0 - up) * detail;
	h += strata * 0.3;

	vec3 col = base * (0.84 + 0.32 * n * detail) * (1.0 + 0.07 * rip) * (1.0 - 0.08 * strata);
	col *= mix(0.93, 1.05, n2);

	// Bump mapping from the procedural height (surface-gradient method).
	float hb = h * 0.05 * bump;
	vec3 dpdx = dFdx(VERTEX);
	vec3 dpdy = dFdy(VERTEX);
	vec3 r1 = cross(dpdy, NORMAL);
	vec3 r2 = cross(NORMAL, dpdx);
	float det = dot(dpdx, r1);
	vec3 grad = sign(det) * (dFdx(hb) * r1 + dFdy(hb) * r2);
	NORMAL = normalize(abs(det) * NORMAL - grad);

	ALBEDO = col;
	ROUGHNESS = roughness;

	float depth = max(0.0, -wpos.y);
	float cs = caustic_strength * step(wpos.y, -0.3) * exp(-depth / 14.0) * pow(up, 1.5);
	if (cs > 0.002) {
		vec2 cuv = wpos.xz * 0.32;
		float t = TIME * 0.9;
		float c = caustic_layer(cuv, t) * 0.6 + caustic_layer(cuv * 1.37 + 3.1, t * 1.3 + 1.0) * 0.5;
		EMISSION = col * c * cs * 0.9;
	}
}
