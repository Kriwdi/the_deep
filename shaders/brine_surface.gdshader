shader_type spatial;
// The surface of a brine lake on the sea floor: heavy, nearly still, a
// dark mirror with slow, long ripples and a pale sheen at grazing angles.
render_mode cull_disabled;

uniform vec4 deep : source_color = vec4(0.02, 0.04, 0.045, 1.0);
uniform vec4 sheen : source_color = vec4(0.35, 0.75, 0.65, 1.0);

void fragment() {
	vec3 wp = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float t = TIME * 0.35;
	float r1 = sin(wp.x * 0.9 + t) * sin(wp.z * 0.7 - t * 0.8);
	float r2 = sin(wp.x * 2.3 - wp.z * 1.7 + t * 1.6);
	vec2 slope = vec2(cos(wp.x * 0.9 + t) * 0.9 * sin(wp.z * 0.7 - t * 0.8) + cos(wp.x * 2.3 - wp.z * 1.7 + t * 1.6) * 0.4,
			cos(wp.z * 0.7 - t * 0.8) * 0.7 * sin(wp.x * 0.9 + t) - cos(wp.x * 2.3 - wp.z * 1.7 + t * 1.6) * 0.3);
	NORMAL_MAP = normalize(vec3(slope * 0.12, 1.0)) * 0.5 + 0.5;
	float fres = pow(1.0 - abs(dot(NORMAL, VIEW)), 4.0);
	ALBEDO = deep.rgb;
	METALLIC = 0.6;
	ROUGHNESS = 0.05;
	EMISSION = sheen.rgb * (0.015 + fres * 0.16 + (r1 * 0.5 + 0.5) * max(r2, 0.0) * 0.05);
}
