shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;

// A flame on an upright card that turns to face the camera.
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], vec4(0.0, 1.0, 0.0, 0.0), INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

void fragment() {
	float up = 1.0 - UV.y;
	float wave = texture(noise, vec2(UV.x * 0.5, UV.y * 0.35 + TIME * 0.45)).r - 0.5;
	float across = abs(UV.x - 0.5 + wave * up * 0.7) * 2.0;
	float edge = (1.0 - up) * 0.85 + 0.05 * sin(TIME * 9.0);
	float heat = 1.0 - across / max(edge, 0.01);
	ALBEDO = mix(vec3(0.85, 0.12, 0.01), vec3(1.0, 0.72, 0.20), clamp(heat * 1.5, 0.0, 1.0));
	ALPHA = smoothstep(0.0, 0.25, heat) * smoothstep(0.0, 0.08, up);
}
