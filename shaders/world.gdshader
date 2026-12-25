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
// Optional scanned detail (CC0): texture luminance modulates the colour,
// its normal map adds real surface structure. Brown vertex colours pick
// the second ("wood") set. Object-space triplanar so it sticks to props.
uniform bool use_tex = false;
uniform bool wood_by_color = false;
uniform sampler2D tex_a : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D wood_a : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D wood_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float tex_tile = 1.5;
// Scanned grime on plain painted surfaces (BuildKit.mat): pits, stains and
// a little roughness variation, so nothing reads as flat plastic.
uniform float grime = 0.0;
uniform float grime_tile = 1.6;
uniform sampler2D grime_a : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grime_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grime_r : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float tex_strength = 0.8;
// Rust runs over any paint (wrecks, containers, mine gear): the dark drips
// of a scanned rust-streaked plate, on side faces only, darkening the paint
// to rust brown wherever the scan is dark.
uniform float streaks = 0.0;
uniform float streak_tile = 2.5;
uniform sampler2D streak_a : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
global uniform float caustic_strength;
varying vec3 opos;
varying vec3 onorm;

varying vec3 wpos;
varying vec3 wnorm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnorm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	opos = VERTEX;
	onorm = NORMAL;
}

vec3 unpack_n(vec4 t) {
	vec2 xy = t.xy * 2.0 - 1.0;
	return vec3(xy, sqrt(max(0.0, 1.0 - dot(xy, xy))));
}

// Triplanar albedo luminance (x) and object-space normal (yzw).
vec4 tri_detail(sampler2D a, sampler2D nm, vec3 p, vec3 n) {
	vec3 w = pow(abs(n), vec3(4.0));
	w /= (w.x + w.y + w.z);
	vec2 ux = p.zy / tex_tile;
	vec2 uy = p.xz / tex_tile;
	vec2 uz = p.xy / tex_tile;
	vec3 al = texture(a, ux).rgb * w.x + texture(a, uy).rgb * w.y + texture(a, uz).rgb * w.z;
	vec3 tx = unpack_n(texture(nm, ux));
	vec3 ty = unpack_n(texture(nm, uy));
	vec3 tz = unpack_n(texture(nm, uz));
	tx = vec3(tx.xy + n.zy, abs(tx.z) * n.x);
	ty = vec3(ty.xy + n.xz, abs(ty.z) * n.y);
	tz = vec3(tz.xy + n.xy, abs(tz.z) * n.z);
	vec3 nn = normalize(tx.zyx * w.x + ty.xzy * w.y + tz.xyz * w.z);
	return vec4(dot(al, vec3(0.299, 0.587, 0.114)), nn);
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

	float rough = roughness;
	if (use_tex) {
		vec3 on = normalize(onorm);
		vec4 d = tri_detail(tex_a, tex_n, opos, on);
		bool is_wood = false;
		if (wood_by_color && base.r > base.b * 1.35 && base.r > 0.25) {
			vec4 dw = tri_detail(wood_a, wood_n, opos * vec3(1.0, 1.0, 0.35), on);
			col = base * mix(1.0, dw.x * 2.0, tex_strength);
			d.yzw = dw.yzw;
			is_wood = true;
		} else {
			col = base * mix(1.0, d.x * 1.9, tex_strength * 0.6);
		}
		if (streaks > 0.0 && !is_wood) {
			vec3 sp = opos / streak_tile;
			vec2 sw = abs(on.xz) + 1e-4;
			sw /= (sw.x + sw.y);
			float sr = texture(streak_a, sp.zy).r * sw.x + texture(streak_a, sp.xy).r * sw.y;
			float side = 1.0 - smoothstep(0.55, 0.85, abs(on.y));
			// Big patches decide where the paint has given up.
			float patch = smoothstep(0.32, 0.62, fbm(wpos * 0.18 + 3.0));
			float m = smoothstep(0.15, 0.04, sr) * side * mix(0.45, 1.0, patch) * streaks;
			vec3 rust = vec3(0.3, 0.15, 0.07) * (0.55 + sr * 3.0);
			col = mix(col, rust, clamp(m, 0.0, 1.0));
			rough = mix(rough, 0.95, m);
		}
		vec3 wn = normalize((MODEL_MATRIX * vec4(d.yzw, 0.0)).xyz);
		NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
	}
	if (grime > 0.0 && !use_tex) {
		vec3 gw = pow(abs(wnorm), vec3(4.0));
		gw /= (gw.x + gw.y + gw.z);
		vec3 gp = wpos / grime_tile;
		vec3 ga = texture(grime_a, gp.zy).rgb * gw.x + texture(grime_a, gp.xz).rgb * gw.y + texture(grime_a, gp.xy).rgb * gw.z;
		float gl = dot(ga, vec3(0.299, 0.587, 0.114));
		col *= mix(1.0, gl * 2.0, grime * 0.55);
		float gr = texture(grime_r, gp.zy).g * gw.x + texture(grime_r, gp.xz).g * gw.y + texture(grime_r, gp.xy).g * gw.z;
		rough = clamp(roughness * mix(1.0, gr * 1.4, grime), 0.05, 1.0);
		vec3 tx = unpack_n(texture(grime_n, gp.zy));
		vec3 ty = unpack_n(texture(grime_n, gp.xz));
		vec3 tz = unpack_n(texture(grime_n, gp.xy));
		vec3 n0 = normalize(wnorm);
		tx = vec3(tx.xy + n0.zy, abs(tx.z) * n0.x);
		ty = vec3(ty.xy + n0.xz, abs(ty.z) * n0.y);
		tz = vec3(tz.xy + n0.xy, abs(tz.z) * n0.z);
		vec3 gn = normalize(tx.zyx * gw.x + ty.xzy * gw.y + tz.xyz * gw.z);
		vec3 gv = normalize((VIEW_MATRIX * vec4(gn, 0.0)).xyz);
		NORMAL = normalize(NORMAL + (gv - normalize((VIEW_MATRIX * vec4(n0, 0.0)).xyz)) * grime);
	}
	ALBEDO = col;
	ROUGHNESS = rough;

	float depth = max(0.0, -wpos.y);
	float cs = caustic_strength * step(wpos.y, -0.3) * exp(-depth / 14.0) * pow(up, 1.5);
	if (cs > 0.002) {
		vec2 cuv = wpos.xz * 0.32;
		float t = TIME * 0.9;
		float c = caustic_layer(cuv, t) * 0.6 + caustic_layer(cuv * 1.37 + 3.1, t * 1.3 + 1.0) * 0.5;
		EMISSION = col * c * cs * 0.9;
	}
}
