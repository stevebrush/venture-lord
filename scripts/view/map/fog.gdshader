shader_type spatial;
render_mode unshaded, cull_disabled, depth_test_disabled, depth_draw_never, shadows_disabled;

// Laid over the whole picture once it has been drawn. For each point on the screen it
// works out what place that is, and hides it if nobody has been there, or dims it if
// nobody is there now.
uniform sampler2D depth_picture : hint_depth_texture, repeat_disable, filter_nearest;
uniform sampler2D explored : repeat_disable, filter_linear;  // 1 for what has been seen.
uniform sampler2D in_sight : repeat_disable, filter_linear;  // 1 for what can be seen now.
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform float size = 160.0;
uniform float sea_level = -0.13;

void vertex() {
	POSITION = vec4(VERTEX.xy * 2.0, 1.0, 1.0);
}

void fragment() {
	float depth = textureLod(depth_picture, SCREEN_UV, 0.0).r;
	vec4 seen_at = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	vec3 place = (INV_VIEW_MATRIX * vec4(seen_at.xyz / seen_at.w, 1.0)).xyz;
	vec3 back = INV_VIEW_MATRIX[2].xyz;  // Towards the camera.
	place += back * max(sea_level - place.y, 0.0) / back.y;  // The top of the sea and not its bed.

	vec2 drift = vec2(TIME * 0.006, TIME * 0.004);
	// The mist lies flat, or its pattern would show the hills under it.
	vec2 flat_at = place.xz + back.xz * (sea_level - place.y) / back.y;
	float broad = texture(noise, flat_at * 0.011 + drift).r;
	float fine = texture(noise, flat_at * 0.034 - drift * 1.7).r;
	vec2 at = (place.xz + 0.5) / size;
	vec2 near = vec2(0.7 / size, 0.0);
	float known = texture(explored, at + near.xy).r + texture(explored, at - near.xy).r;
	known = (known + texture(explored, at + near.yx).r + texture(explored, at - near.yx).r) / 4.0;
	float hidden = 1.0 - smoothstep(0.30, 0.78, known + (texture(noise, place.xz * 0.085).r - 0.5) * 0.55);
	float unwatched = 1.0 - smoothstep(0.15, 0.75, texture(in_sight, at).r);

	vec3 mist = mix(vec3(0.0075, 0.0090, 0.0115), vec3(0.0210, 0.0240, 0.0290), smoothstep(0.22, 0.80, broad * 0.62 + fine * 0.38));
	vec3 dusk = vec3(0.020, 0.028, 0.040);
	ALBEDO = mix(dusk, mist, hidden);
	ALPHA = depth <= 0.0 ? 0.0 : mix(unwatched * 0.42, 1.0, hidden);  // Nothing is drawn past the edge.
}
