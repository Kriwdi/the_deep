shader_type canvas_item;
// Full-screen effects: pressure-strain blur/wobble, vignette, damage and
// low-oxygen tints.

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float blur = 0.0;
uniform float wobble = 0.0;
uniform float vignette = 0.35;
uniform vec4 tint : source_color = vec4(0.0, 0.0, 0.0, 0.0);

void fragment() {
	vec2 uv = SCREEN_UV;
	uv += vec2(sin(TIME * 1.7 + uv.y * 8.0), cos(TIME * 1.3 + uv.x * 6.0)) * 0.004 * wobble;
	vec3 c = textureLod(screen_tex, uv, blur).rgb;
	float d = distance(SCREEN_UV, vec2(0.5));
	c = mix(c, tint.rgb, tint.a * smoothstep(0.15, 0.75, d));
	c *= 1.0 - smoothstep(0.4, 0.9, d) * vignette;
	COLOR = vec4(c, 1.0);
}
