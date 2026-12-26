shader_type spatial;
render_mode unshaded, cull_disabled, depth_test_disabled, depth_draw_never, shadows_disabled;
stencil_mode write, compare_always, 1;

// Draws nothing, but marks where on the screen something is, whatever stands in front of
// it, so that hidden_line.gdshader can keep to the outside.

void fragment() {
	ALBEDO = vec3(0.0);
	ALPHA = 0.0;
}
