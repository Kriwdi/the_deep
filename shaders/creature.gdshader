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
uniform float sheen = 0.35;
uniform float glow = 0.0;
uniform bool use_custom = false;
uniform bool custom_beat = false;
uniform float clock = -1.0;
uniform float bend = 0.0;
global uniform float caustic_strength;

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
		v_tip = t;
		vec3 wp = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
		float s = TIME * sp + ph + wp.x * 0.7 + wp.z * 0.5 + VERTEX.x * 3.0;
		VERTEX.x += sin(s) * amp * t * t * height;
		VERTEX.z += cos(s * 0.8 + 1.3) * amp * 0.7 * t * t * height;
	}
}

void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 1.0 - sheen;
	SPECULAR = 0.3 + sheen * 0.5;
	float rim = pow(1.0 - abs(dot(NORMAL, VIEW)), 3.0);
	EMISSION = COLOR.rgb * (glow * (0.6 + 0.4 * v_tip) + rim * sheen * 0.25 * caustic_strength);
}
