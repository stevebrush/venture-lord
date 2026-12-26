shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled;

// Firelight at the windows and doors of a home, added to what is behind it. It also hides
// some of that, or it would not show on snow, which can get no brighter. Points with a
// color of 1 in alpha are the opening itself, and the rest are the glow round it and on the
// ground outside. Each opening has its own number in red, so that no two flicker together.
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;

varying flat float flicker;

void vertex() {
	vec3 place = MODEL_MATRIX[3].xyz;
	float own = COLOR.r * 5.9 + place.x * 0.131 + place.z * 0.077;
	// A slow swell, with a slight tremble. Any more than this is hard to look at.
	float swell = textureLod(noise, vec2(TIME * 0.055 + own, own), 0.0).r;
	float quick = textureLod(noise, vec2(TIME * 0.18 + own * 3.0, own + 0.5), 0.0).r;
	flicker = clamp(0.88 + (swell - 0.5) * 0.45 + (quick - 0.5) * 0.22, 0.70, 1.10);
}

void fragment() {
	vec2 from_middle = UV * 2.0 - 1.0;
	if (COLOR.a > 0.5) {
		// Brightest low down, where the hearth is.
		float low = smoothstep(1.3, 0.0, length((UV - vec2(0.5, 0.72)) * vec2(1.3, 1.0)));
		ALBEDO = mix(vec3(0.42, 0.105, 0.012), vec3(1.0, 0.50, 0.11), low * flicker) * flicker * COLOR.b;
		ALPHA = 1.0;
	} else {
		float near = max(0.0, 1.0 - length(from_middle));
		float glow = near * near * flicker * COLOR.b;
		ALBEDO = vec3(1.0, 0.38, 0.08) * glow * 1.9;
		ALPHA = clamp(glow * 2.0, 0.0, 0.85);
	}
}
