shader_type spatial;
render_mode diffuse_lambert_wrap, specular_disabled;

// Wood, thatch and daub: a color for each point, streaked along the grain, which
// runs along U.
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform vec2 streak = vec2(0.35, 5.0);
uniform float strength = 0.6;

global uniform float season_snow;

// How worn out a building is: it grays, moss grows on what faces the sky, and then there are holes.
instance uniform float worn = 0.0;

varying float up;

// It stands before the building that is chosen, and lets the eye through, a dot at a time.
instance uniform float faint = 0.0;

void vertex() {
	up = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz).y;
}

void fragment() {
	if (faint > float((int(FRAGCOORD.x) + int(FRAGCOORD.y)) % 2 * 2 + int(FRAGCOORD.y) % 2) * 0.25 + 0.01) {
		discard;
	}
	float line = texture(noise, UV * streak).r;
	float fleck = texture(noise, UV * streak * 2.7 + 0.4).r;
	ALBEDO = COLOR.rgb * (1.0 + strength * (line * 0.65 + fleck * 0.35 - 0.5) * 2.0);
	if (worn > 0.0) {
		float gray = dot(ALBEDO, vec3(0.3, 0.55, 0.15));
		ALBEDO = mix(ALBEDO, vec3(gray) * vec3(0.80, 0.82, 0.78), worn * 0.60);
		float patch_ = texture(noise, UV * 0.37 + 0.13).r * 0.6 + texture(noise, UV * 0.9 + 0.7).r * 0.4;
		float roof = smoothstep(0.30, 0.60, up);
		float moss = smoothstep(0.62 - worn * 0.24, 0.72 - worn * 0.24, patch_) * smoothstep(0.15, 0.45, worn);
		ALBEDO = mix(ALBEDO, vec3(0.095, 0.135, 0.040) * (0.7 + fleck * 0.6), moss * roof * 0.80);
		float gap = texture(noise, UV * 0.19 + 0.31).r * 0.8 + fleck * 0.2;  // A few big ones, ragged at the edge.
		float hole = smoothstep(0.37, 0.34, gap + (1.0 - worn) * 0.20);
		ALBEDO = mix(ALBEDO, vec3(0.012, 0.010, 0.008), hole * roof * step(0.4, worn));
	}
	// Snow on whatever faces the sky, with the thatch showing through in streaks.
	float lies = smoothstep(0.30, 0.62, up) * season_snow * (0.72 + fleck * 0.45);
	ALBEDO = mix(ALBEDO, vec3(0.82, 0.84, 0.87), smoothstep(0.25, 0.80, lies) * 0.93);
}
