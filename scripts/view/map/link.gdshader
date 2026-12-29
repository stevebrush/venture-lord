shader_type spatial;
render_mode unshaded, cull_back, depth_test_disabled, depth_draw_never, shadows_disabled;

// A pipe on the ground from one building to another, which shows through whatever is before it. UV.x is how far along it, in
// cells, and TANGENT the way it runs. With UV2.x at 1, pale arrowheads run along it, the way that what it stands for goes.

varying vec3 along;

void vertex() {
	along = (MODELVIEW_MATRIX * vec4(TANGENT, 0.0)).xyz;
}

void fragment() {
	vec3 color = pow(COLOR.rgb, vec3(2.2));
	// How far it is from the middle of the pipe to its side, as it is seen: 0 to 1.
	float aside = abs(dot(normalize(NORMAL), normalize(cross(along, vec3(0.0, 0.0, 1.0)) + vec3(0.00001))));
	float at = fract((UV.x + aside * 0.30) * 0.85 - TIME * 0.55);  // The point goes first, and the sides come after.
	float head = smoothstep(0.42, 0.46, at) * (1.0 - smoothstep(0.94, 0.98, at)) * UV2.x;
	color = mix(color, min(color * 1.5 + vec3(0.30), vec3(1.0)), head);
	// Lit from above, or it would look flat.
	vec3 up = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	float light = dot(normalize(NORMAL), normalize(up * 0.8 + vec3(-0.25, 0.0, 0.9)));
	color *= mix(0.22, 1.25, smoothstep(0.05, 0.95, light));
	color += vec3(0.35) * smoothstep(0.975, 1.0, light);
	ALBEDO = color;
	ALPHA = COLOR.a;
}
