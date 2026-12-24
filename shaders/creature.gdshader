shader_type spatial;
render_mode diffuse_burley, cull_disabled;
// Vertex-coloured creatures with procedural motion:
//  mode 0: fish – a body wave travelling from head (-Z) to tail (+Z)
//  mode 1: ray  – wings flap with distance from the centre line
//  mode 2: sway – tentacles / fronds sway, more towards the tip (+Y)
// Multimesh instances pass (phase, speed) in INSTANCE_CUSTOM.xy; with
// custom_beat they pass the tail beat (cycles, fract) in z and the body bend
// in w. Single creatures drive `clock` (beat phase, radians) and `bend`
// from script so the tail can speed up without jumping.

uniform int mode = 0;
uniform float length = 0.4;
uniform float amp = 0.08;
uniform float speed = 6.0;
uniform float phase = 0.0;
uniform float height = 1.0;
// Thin blades (sea grass): widen with distance so a blade never shrinks
// below a pixel or two (thin slivers shimmer as they sway).
uniform float widen = 0.0;
uniform float sheen = 0.35;
uniform float glow = 0.0;
uniform bool use_custom = false;
uniform bool custom_beat = false;
uniform float clock = -1.0;
uniform float bend = 0.0;
global uniform float caustic_strength;
// Divers pushing through plants (Plants.update): xyz centre, w radius.
global uniform vec4 push0;
global uniform vec4 push1;
global uniform vec4 push2;
global uniform vec4 push3;
global uniform vec4 push4;
global uniform vec4 push5;

vec3 push_one(vec3 wp, vec4 pu) {
	if (pu.w <= 0.0) {
		return vec3(0.0);
	}
	vec2 d = wp.xz - pu.xz;
	float dist = length(d);
	float dy = wp.y - pu.y;
	// Below the diver the push fades fast; above, the frond is carried
	// along with the part that gives way, so it bends instead of kinking.
	float fy = dy > 0.0 ? 1.0 - smoothstep(pu.w * 1.5, pu.w * 6.0, dy) : 1.0 - smoothstep(pu.w * 0.5, pu.w * 1.3, -dy);
	float f = (1.0 - smoothstep(0.0, pu.w * 1.15, dist)) * fy;
	vec2 dir = dist > 0.001 ? d / dist : vec2(1.0, 0.0);
	return vec3(dir.x, -0.3, dir.y) * f * pu.w * 1.25;
}

vec3 plant_push(vec3 wp) {
	return push_one(wp, push0) + push_one(wp, push1) + push_one(wp, push2)
			+ push_one(wp, push3) + push_one(wp, push4) + push_one(wp, push5);
}

varying float v_tip;

void vertex() {
	float ph = phase;
	float sp = speed;
	if (use_custom) {
		ph += INSTANCE_CUSTOM.x * 6.2831;
		sp *= 0.7 + INSTANCE_CUSTOM.y * 0.6;
	}
	float beat = clock >= 0.0 ? clock : TIME * sp;
	float bd = bend;
	if (use_custom && custom_beat) {
		beat = INSTANCE_CUSTOM.z * 6.2831;
		bd = INSTANCE_CUSTOM.w;
	}
	if (mode == 0) {
		float t = clamp((VERTEX.z + length * 0.3) / (length * 1.3), 0.0, 1.0);
		VERTEX.x += sin(beat + ph - VERTEX.z / length * 4.0) * amp * length * t * t;
		// The whole body curves into a turn (head and tail towards the inside).
		float zz = VERTEX.z / length;
		VERTEX.x += bd * zz * zz * length * 0.5;
	} else if (mode == 1) {
		float w = abs(VERTEX.x);
		VERTEX.y += sin(beat + ph - w * 0.8) * amp * w * w;
	} else {
		float t = clamp(VERTEX.y / height, 0.0, 1.0);
		if (widen > 0.0) {
			float cd = length((MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz);
			VERTEX.xz *= 1.0 + widen * max(cd - 3.0, 0.0);
		}
		v_tip = t;
		vec3 wp = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
		float s = TIME * sp + ph + wp.x * 0.7 + wp.z * 0.5 + VERTEX.x * 3.0;
		VERTEX.x += sin(s) * amp * t * t * height;
		VERTEX.z += cos(s * 0.8 + 1.3) * amp * 0.7 * t * t * height;
		// Bend away from a diver swimming through: the root stays put, the
		// upper part gives way (the whole frond above the diver too).
		vec3 bw = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		vec3 pw = plant_push(bw) * min(1.0, t * 2.5);
		VERTEX += inverse(mat3(MODEL_MATRIX)) * pw;
	}
}

void fragment() {
	ALBEDO = COLOR.rgb;
	if (mode == 2) {
		// Thin fronds and blades are lit from both sides (light comes
		// through them) with normals bent towards the sky: as one sways
		// past edge-on it no longer jumps from lit to dark, which read as
		// grass and kelp flickering.
		vec3 up_v = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
		NORMAL = normalize(mix(NORMAL, up_v, 0.55));
		BACKLIGHT = COLOR.rgb * 0.6;
	}
	// Specular anti-aliasing: where the normal turns faster than a pixel
	// can show (small, far or quickly banking bodies), widen the highlight
	// and drop the rim light, so scales never sparkle from frame to frame.
	vec3 dn = fwidth(NORMAL);
	float nvar = clamp(dot(dn, dn) * 6.0, 0.0, 1.0);
	float dist = length(VERTEX);
	float far_k = smoothstep(4.0, 22.0, dist);
	float aa = max(nvar, far_k * 0.8);
	ROUGHNESS = mix(1.0 - sheen, 0.95, aa);
	SPECULAR = mix(0.3 + sheen * 0.5, 0.25, aa);
	float rim = pow(1.0 - abs(dot(NORMAL, VIEW)), 3.0) * (1.0 - aa);
	EMISSION = COLOR.rgb * (glow * (0.6 + 0.4 * v_tip) + rim * sheen * 0.25 * caustic_strength);
}
