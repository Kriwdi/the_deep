shader_type spatial;
render_mode diffuse_burley, cull_disabled;
// Sea floor and canyon walls: four scanned PBR layers (CC0, Poly Haven)
// blended by slope, depth and noise, with triplanar mapping on the walls,
// a depth tint from the vertex colour and animated caustics in the shallows.

uniform sampler2D sand_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D sand_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D sand_arm : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D gravel_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D gravel_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D gravel_arm : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_arm : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D moss_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D moss_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D moss_arm : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;

uniform sampler2D land_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D land_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D land_arm : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float sand_tile = 3.0;
uniform float land_tile = 11.0;
uniform float gravel_tile = 2.5;
uniform float rock_tile = 7.0;
uniform float moss_tile = 4.0;
uniform float normal_strength = 1.2;
uniform vec3 sand_bright = vec3(1.45, 1.38, 1.25);
global uniform float caustic_strength;

varying vec3 wpos;
varying vec3 wnorm;
varying vec3 tint;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnorm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	tint = COLOR.rgb;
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

// Tangent-space normal from an RG (or RGB) normal map, z rebuilt.
vec3 unpack_n(vec4 t) {
	vec2 xy = (t.xy * 2.0 - 1.0) * normal_strength;
	return vec3(xy, sqrt(max(0.0, 1.0 - dot(xy, xy))));
}

// Whiteout blend of three projected tangent normals into a world normal.
vec3 tri_n(vec3 tx, vec3 ty, vec3 tz, vec3 n, vec3 w) {
	tx = vec3(tx.xy + n.zy, abs(tx.z) * n.x);
	ty = vec3(ty.xy + n.xz, abs(ty.z) * n.y);
	tz = vec3(tz.xy + n.xy, abs(tz.z) * n.z);
	return normalize(tx.zyx * w.x + ty.xzy * w.y + tz.xyz * w.z);
}

// Top-projected tangent normal to world space around the surface normal.
vec3 top_n(vec3 t, vec3 n) {
	return t.x * vec3(1.0, 0.0, 0.0) + t.y * vec3(0.0, 0.0, 1.0) + t.z * n;
}

void fragment() {
	vec3 n = normalize(wnorm);
	float up = clamp(n.y, 0.0, 1.0);
	float big = fbm(wpos * 0.045);
	float mid = vnoise(wpos * 0.21 + 5.0);
	float depth = max(0.0, -wpos.y);

	float flat_w = smoothstep(0.62, 0.86, up + (mid - 0.5) * 0.25);
	float gravel_w = smoothstep(0.52, 0.62, big + mid * 0.25) * flat_w;
	float sand_w = flat_w - gravel_w;
	float wall_w = 1.0 - flat_w;
	float moss_w = wall_w * smoothstep(0.1, 0.55, up + (big - 0.5) * 0.6) * (1.0 - smoothstep(14.0, 34.0, depth));
	float rock_w = wall_w - moss_w;

	// Flat layers: top-down projection; a second, larger lookup of the sand
	// breaks visible tiling.
	vec2 us = wpos.xz / sand_tile;
	vec2 us2 = (wpos.xz + 37.0) / (sand_tile * 2.7);
	vec2 ug = wpos.xz / gravel_tile + 0.5;
	float m2 = smoothstep(0.35, 0.65, vnoise(wpos * 0.11)) * 0.6;
	vec3 alb = mix(texture(sand_albedo, us).rgb, texture(sand_albedo, us2).rgb, m2) * sand_bright * sand_w
			+ texture(gravel_albedo, ug).rgb * 1.1 * gravel_w;
	vec3 arm = texture(sand_arm, us).rgb * sand_w + texture(gravel_arm, ug).rgb * gravel_w;
	vec3 nw = top_n(unpack_n(texture(sand_normal, us)), n) * sand_w
			+ top_n(unpack_n(texture(gravel_normal, ug)), n) * gravel_w;

	// Walls: triplanar rock and moss.
	vec3 w = pow(abs(n), vec3(4.0));
	w /= (w.x + w.y + w.z);
	vec2 rx = wpos.zy / rock_tile;
	vec2 ry = wpos.xz / rock_tile + 0.37;
	vec2 rz = wpos.xy / rock_tile + 0.71;
	vec2 mx = wpos.zy / moss_tile;
	vec2 my = wpos.xz / moss_tile + 0.37;
	vec2 mz = wpos.xy / moss_tile + 0.71;
	alb += (texture(rock_albedo, rx).rgb * w.x + texture(rock_albedo, ry).rgb * w.y + texture(rock_albedo, rz).rgb * w.z) * rock_w;
	alb += (texture(moss_albedo, mx).rgb * w.x + texture(moss_albedo, my).rgb * w.y + texture(moss_albedo, mz).rgb * w.z) * moss_w;
	arm += (texture(rock_arm, rx).rgb * w.x + texture(rock_arm, ry).rgb * w.y + texture(rock_arm, rz).rgb * w.z) * rock_w;
	arm += (texture(moss_arm, mx).rgb * w.x + texture(moss_arm, my).rgb * w.y + texture(moss_arm, mz).rgb * w.z) * moss_w;
	nw += tri_n(unpack_n(texture(rock_normal, rx)), unpack_n(texture(rock_normal, ry)), unpack_n(texture(rock_normal, rz)), n, w) * rock_w;
	nw += tri_n(unpack_n(texture(moss_normal, mx)), unpack_n(texture(moss_normal, my)), unpack_n(texture(moss_normal, mz)), n, w) * moss_w;

	// Above the sea: dark wet sand along the waterline, then dry grass and
	// scrub on the flats (the moss scan, bleached and yellowed in patches),
	// bare rock on the cliffs.
	float land = smoothstep(0.9, 3.2, wpos.y + (big - 0.5) * 2.5) * smoothstep(0.55, 0.8, up + (mid - 0.5) * 0.2);
	if (land > 0.001) {
		// Two lookups at different scales and angles hide the tiling.
		vec2 ul = wpos.xz / land_tile + 0.13;
		vec2 ul2 = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * wpos.xz / (land_tile * 2.9) + 0.71;
		float mx2 = smoothstep(0.3, 0.7, vnoise(wpos * 0.06 + 11.0));
		vec3 g = mix(texture(land_albedo, ul).rgb, texture(land_albedo, ul2).rgb, mx2);
		float dry = smoothstep(0.35, 0.7, big + (mid - 0.5) * 0.5);
		vec3 grass = g * mix(vec3(0.95, 1.05, 0.8), vec3(1.2, 1.08, 0.8), dry);
		alb = mix(alb, grass, land);
		arm = mix(arm, mix(texture(land_arm, ul).rgb, texture(land_arm, ul2).rgb, mx2), land);
		nw = mix(nw, top_n(unpack_n(texture(land_normal, ul)), n), land);
	}
	float wet = smoothstep(-0.8, -0.2, wpos.y) * (1.0 - smoothstep(0.3, 1.1, wpos.y + (mid - 0.5) * 0.4));
	alb *= 1.0 - wet * 0.38;
	arm.g *= 1.0 - wet * 0.55;
	alb *= mix(0.82, 1.12, big) * tint;
	vec3 wn = normalize(nw);
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
	ALBEDO = alb;
	ROUGHNESS = clamp(arm.g * 1.05, 0.3, 1.0);
	AO = arm.r;
	AO_LIGHT_AFFECT = 0.6;
	METALLIC = 0.0;
	SPECULAR = 0.35;

	float cs = caustic_strength * step(wpos.y, -0.3) * exp(-depth / 16.0) * pow(max(wn.y, 0.0), 1.5);
	vec2 cuv = wpos.xz * 0.3 + vec2(wn.x, wn.z) * 0.15;
	float t = TIME * 0.9;
	float c = caustic_layer(cuv, t) * 0.6 + caustic_layer(cuv * 1.37 + 3.1, t * 1.3 + 1.0) * 0.5;
	EMISSION = alb * c * cs * 1.1;
}
