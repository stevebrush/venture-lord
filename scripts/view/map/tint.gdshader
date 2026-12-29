shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never, shadows_disabled;

// A color laid over a building. It is held a little nearer to the camera than the building is, or the two would be drawn at the
// same depth, and it would come and go from one frame to the next.

uniform vec4 color : source_color;
uniform float nearer = 0.03;  // Tiles.

void vertex() {
	vec4 seen = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	seen.z += nearer;
	POSITION = PROJECTION_MATRIX * seen;
}

void fragment() {
	ALBEDO = color.rgb;
	ALPHA = color.a;
}
