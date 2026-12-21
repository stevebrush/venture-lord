shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled;

// Clumps of leaves are drawn on flat cards. Normals point out from the middle of
// the tree rather than off the card, so the whole crown is lit as one round thing.
// A card has UVs from 0 to 1. Anything solid, such as a trunk, has them below 0.
uniform sampler2D picture : source_color, repeat_disable, filter_linear_mipmap;

varying vec3 out_of_crown;

void vertex() {
	vec3 place = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float sway = sin(TIME * 1.1 + place.x * 0.7 + place.z * 0.9) + 0.5 * sin(TIME * 2.3 + VERTEX.y * 3.0 + place.x);
	VERTEX.x += sway * 0.010 * VERTEX.y * VERTEX.y;
	out_of_crown = normalize((MODELVIEW_NORMAL_MATRIX * NORMAL));
}

void fragment() {
	vec4 leaf = vec4(1.0);
	if (UV.x >= 0.0) {
		leaf = texture(picture, UV);
		ALPHA = leaf.a;
		ALPHA_SCISSOR_THRESHOLD = 0.45;
	}
	ALBEDO = COLOR.rgb * leaf.rgb;
	NORMAL = normalize(out_of_crown);
}
