shader_type spatial;
render_mode cull_disabled, depth_draw_always, specular_schlick_ggx;
// Sea surface.
// Above: Gerstner swell plus fine scrolling ripples, refraction of what lies
// below, colour absorbed with the water's depth (turquoise over sand, deep
// blue over the drop-offs), sky reflection by Fresnel, sun glitter, and
// foam where the waves lap at rocks, the shore and the boat.
// Below: the bright Snell's window straight up, rippling, with the sun in
// it; outside the window the surface mirrors the dim water (total internal
// reflection) and fades into the murk with distance.

uniform vec4 shallow_color : source_color = vec4(0.1, 0.62, 0.6, 1.0);
uniform vec4 deep_color : source_color = vec4(0.01, 0.12, 0.2, 1.0);
uniform vec4 under_color : source_color = vec4(0.55, 0.85, 0.92, 0.88);
uniform float wave = 1.0;
uniform float clarity = 0.16;  // absorption per metre
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
global uniform float day_light;

varying vec3 wpos;
varying float crest;

// One Gerstner wave: direction, wavelength, steepness, speed factor.
vec3 gerstner(vec2 p, vec2 dir, float len, float steep, float t, inout vec3 tangent, inout vec3 binormal) {
	float k = TAU / len;
	float c = sqrt(9.8 / k);
	vec2 d = normalize(dir);
	float f = k * (dot(d, p) - c * t);
	float a = steep / k;
	tangent += vec3(-d.x * d.x * steep * sin(f), d.x * steep * cos(f), -d.x * d.y * steep * sin(f));
	binormal += vec3(-d.x * d.y * steep * sin(f), d.y * steep * cos(f), -d.y * d.y * steep * sin(f));
	return vec3(d.x * a * cos(f), a * sin(f), d.y * a * cos(f));
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), u.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), u.x), u.y);
}

// Small ripples as a height field; its gradient bends the normal.
float ripple(vec2 p, float t) {
	return vnoise(p * 1.3 + vec2(t * 0.35, t * 0.2)) * 0.5
			+ vnoise(p * 2.9 - vec2(t * 0.5, -t * 0.42)) * 0.3
			+ vnoise(p * 6.7 + vec2(-t * 0.9, t * 0.7)) * 0.2;
}

void vertex() {
	vec2 p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	vec3 tangent = vec3(1, 0, 0);
	vec3 binormal = vec3(0, 0, 1);
	vec3 off = vec3(0.0);
	float t = TIME;
	off += gerstner(p, vec2(1.0, 0.3), 23.0, 0.07 * wave, t, tangent, binormal);
	off += gerstner(p, vec2(0.6, 1.0), 14.0, 0.06 * wave, t, tangent, binormal);
	off += gerstner(p, vec2(-0.4, 1.0), 8.5, 0.05 * wave, t, tangent, binormal);
	off += gerstner(p, vec2(1.0, -0.7), 5.1, 0.04 * wave, t, tangent, binormal);
	off += gerstner(p, vec2(-1.0, -0.2), 3.2, 0.03 * wave, t, tangent, binormal);
	VERTEX += off;
	NORMAL = normalize(cross(binormal, tangent));
	crest = off.y;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// Ripple normal from the noise gradient, faded out with distance so the
	// far sea stays calm instead of shimmering.
	float dist = length(VERTEX);
	float e = 0.08;
	vec2 p = wpos.xz;
	float h0 = ripple(p, TIME);
	float hx = ripple(p + vec2(e, 0.0), TIME);
	float hz = ripple(p + vec2(0.0, e), TIME);
	float rs = 0.32 * (1.0 - smoothstep(20.0, 120.0, dist));
	vec3 n_geo = NORMAL;
	vec3 n_world = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	n_world = normalize(n_world + vec3(-(hx - h0) / e, 0.0, -(hz - h0) / e) * rs);
	vec3 n = normalize((VIEW_MATRIX * vec4(n_world, 0.0)).xyz);
	if (FRONT_FACING) {
		NORMAL = n;
		float facing = clamp(dot(n, VIEW), 0.0, 1.0);
		// How much water lies between the surface and what is behind it.
		vec2 uv = SCREEN_UV + n_world.xz * 0.035 * (1.0 - smoothstep(10.0, 60.0, dist));
		float d_raw = texture(depth_tex, uv).r;
		vec4 vp = INV_PROJECTION_MATRIX * vec4(uv * 2.0 - 1.0, d_raw, 1.0);
		float behind = -vp.z / vp.w;
		if (behind < dist - 0.05) {
			// The refracted ray landed on something in front of the water:
			// fall back to the straight sample.
			uv = SCREEN_UV;
			d_raw = texture(depth_tex, uv).r;
			vp = INV_PROJECTION_MATRIX * vec4(uv * 2.0 - 1.0, d_raw, 1.0);
			behind = -vp.z / vp.w;
		}
		float thick = max(behind - dist, 0.0);
		float trans = exp(-thick * clarity);
		vec3 refr = textureLod(screen_tex, uv, 0.0).rgb;
		vec3 body = mix(deep_color.rgb, shallow_color.rgb, exp(-thick * 0.045));
		vec3 col = mix(body * (0.25 + 0.75 * day_light), refr * mix(vec3(1.0), shallow_color.rgb * 1.4, 0.35), trans);
		// Foam: lapping lines where the water is very shallow, and streaks on
		// the steepest crests.
		float lap = 1.0 - smoothstep(0.0, 0.9, thick);
		float fn = vnoise(p * 2.2 + vec2(TIME * 0.4, 0.0)) * vnoise(p * 5.3 - vec2(0.0, TIME * 0.6));
		float foam = smoothstep(0.08, 0.3, fn * (lap * 2.2 + smoothstep(0.35, 0.6, crest) * 1.4));
		foam *= 1.0 - smoothstep(40.0, 150.0, dist);
		col = mix(col, vec3(0.92, 0.96, 0.97) * (0.3 + 0.7 * day_light), foam * 0.85);
		ALBEDO = col * 0.08;
		EMISSION = col * 0.92;
		// Fresnel is handled by the specular term (sky radiance and the sun).
		SPECULAR = mix(0.5, 0.0, foam);
		ROUGHNESS = mix(0.03, 0.6, foam) + smoothstep(60.0, 300.0, dist) * 0.06;
		METALLIC = 0.0;
		ALPHA = 1.0;
		// Grazing angles: let the radiance show strongly.
		RIM = 0.0;
		float fres = pow(1.0 - facing, 5.0);
		EMISSION *= 1.0 - fres * 0.6;
	} else {
		NORMAL = -n;
		float facing = abs(dot(n, VIEW));
		// Snell's window: ~97 degrees wide, its edge gently broken up by the
		// ripples (mostly the swell's normal, so it does not turn to noise).
		float window = smoothstep(0.6, 0.8, mix(abs(dot(n_geo, VIEW)), facing, 0.3));
		float sun = pow(clamp(facing, 0.0, 1.0), 120.0);
		float near = 1.0 - smoothstep(18.0, 55.0, dist);
		float sparkle = smoothstep(0.62, 0.9, h0) * window;
		vec3 sky = under_color.rgb * (0.25 + 0.45 * window + sparkle * 0.2) + vec3(1.0, 0.95, 0.8) * sun * 1.5;
		vec3 mirror = deep_color.rgb * 1.6;
		ALBEDO = vec3(0.0);
		EMISSION = mix(mirror, sky, window) * day_light * near;
		ALPHA = mix(0.55, 0.92, window) * near;
		ROUGHNESS = 0.2;
		SPECULAR = 0.2;
	}
}
