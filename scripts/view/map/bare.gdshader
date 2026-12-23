shader_type spatial;
render_mode diffuse_lambert, specular_disabled;

// Bare trodden earth, ragged at the edges.
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform float wear = 1.0;  // How bare it is, up to 1.

global uniform float season_snow;

varying vec2 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	float fine = texture(noise, at * 0.6).r;
	float grain = texture(noise, at * 2.1).r;
	vec2 edge = min(UV, 1.0 - UV);
	float inside = min(edge.x, edge.y) * 9.0;
	ALBEDO = mix(vec3(0.20, 0.145, 0.085), vec3(0.32, 0.24, 0.145), fine) * (0.75 + grain * 0.5);
	ALBEDO = mix(ALBEDO, vec3(0.58, 0.60, 0.64), smoothstep(0.35, 0.95, season_snow * (0.55 + fine * 0.6)) * 0.62);  // Trodden.
	ALPHA = smoothstep(0.25, 0.95, inside + (fine - 0.5) * 1.6) * wear;
}
