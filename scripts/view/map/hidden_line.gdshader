shader_type spatial;
render_mode unshaded, cull_disabled, depth_test_inverted, depth_draw_never, shadows_disabled;
stencil_mode read, write, compare_not_equal, 1;

// A line round something, only where it is hidden behind something else. It is the same
// thing again, moved over a little, wherever hidden_mask.gdshader hasn't marked. It is
// drawn once for each way it is moved.

uniform vec4 color : source_color;
uniform vec2 aside;  // As a part of the height of the screen.
uniform float nearer = 0.6;  // Tiles. The ground at its feet doesn't count as in front of it.

void vertex() {
	vec4 seen = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	seen.z += nearer;
	POSITION = PROJECTION_MATRIX * seen;
	POSITION.xy += aside * 2.0 * vec2(VIEWPORT_SIZE.y / VIEWPORT_SIZE.x, 1.0) * POSITION.w;
}

void fragment() {
	ALBEDO = color.rgb;
	ALPHA = color.a;
}
