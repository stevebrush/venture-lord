shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx, cull_disabled;

// Clear, shallow water that runs along V. The color of each point says how deep it is in red, and
// how much it shows in alpha.
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;

void fragment() {
	float slow = texture(noise, UV * vec2(0.9, 0.35) - vec2(0.0, TIME * 0.11)).r;
	float quick = texture(noise, UV * vec2(1.7, 0.6) - vec2(TIME * 0.02, TIME * 0.23)).r;
	float glint = smoothstep(0.66, 0.82, slow * 0.55 + quick * 0.5);
	vec3 color = mix(vec3(0.20, 0.30, 0.25), vec3(0.035, 0.135, 0.150), COLOR.r);
	ALBEDO = color + (slow - 0.5) * 0.05 + glint * 0.16;
	ALPHA = clamp(COLOR.a * (0.80 + COLOR.r * 0.2 + glint * 0.3), 0.0, 1.0);
	ROUGHNESS = 0.16;
	SPECULAR = 0.6;
	NORMAL_MAP = vec3(0.5 + (slow - 0.5) * 0.4, 0.5 + (quick - 0.5) * 0.4, 1.0);
}
