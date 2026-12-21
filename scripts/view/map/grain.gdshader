shader_type spatial;
render_mode diffuse_lambert_wrap, specular_disabled;

// Wood, thatch and daub: a color for each point, streaked along the grain, which
// runs along U.
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform vec2 streak = vec2(0.35, 5.0);
uniform float strength = 0.6;

void fragment() {
	float line = texture(noise, UV * streak).r;
	float fleck = texture(noise, UV * streak * 2.7 + 0.4).r;
	ALBEDO = COLOR.rgb * (1.0 + strength * (line * 0.65 + fleck * 0.35 - 0.5) * 2.0);
}
