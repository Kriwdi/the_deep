shader_type spatial;
// Lantern coral (Lantern Gardens): vertex-coloured growth whose bulbs
// (vertex alpha 1) glow, with slow waves of light rolling through the
// garden in world space, so whole groves pulse together.
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

uniform float glow = 2.2;
uniform float wave_speed = 0.9;
uniform float wave_scale = 0.07;
uniform float flash = 0.0;  // extra light, driven by a script (flash anemones)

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
	vec3 bw = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX += inverse(mat3(MODEL_MATRIX)) * plant_push(bw) * clamp(VERTEX.y * 0.8, 0.0, 1.0);
}

void fragment() {
	ALBEDO = COLOR.rgb * mix(0.55, 0.25, v_mask);
	ROUGHNESS = mix(0.8, 0.35, v_mask);
	float rim = 1.0 - abs(dot(NORMAL, VIEW));
	EMISSION = COLOR.rgb * v_mask * (glow * v_wave + flash) + COLOR.rgb * rim * v_mask * 0.6;
}
