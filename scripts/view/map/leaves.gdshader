shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled;

// Clumps of leaves are drawn on flat cards. Normals point out from the middle of
// the tree rather than off the card, so the whole crown is lit as one round thing.
// A card has UVs from 0 to 1. Anything solid, such as a trunk, has them below 0.
uniform sampler2D picture : source_color, repeat_disable, filter_linear_mipmap;

uniform sampler2D explored : repeat_disable, filter_linear;
uniform float size = 160.0;

varying vec3 out_of_crown;
varying flat vec2 state;  // How far it has faded out, and how brightly it is marked.

void vertex() {
	vec3 place = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float sway = sin(TIME * 1.1 + place.x * 0.7 + place.z * 0.9) + 0.5 * sin(TIME * 2.3 + VERTEX.y * 3.0 + place.x);
	VERTEX.x += sway * 0.010 * VERTEX.y * VERTEX.y;
	state = INSTANCE_CUSTOM.xy;
	if (textureLod(explored, (place.xz + 0.5) / size, 0.0).r < 0.72) {
		VERTEX = vec3(0.0);  // Nobody has seen it yet.
	}
	out_of_crown = normalize((MODELVIEW_NORMAL_MATRIX * NORMAL));
}

// A fixed pattern of 16 levels, for seeing through things without blending.
const float LEVELS[16] = float[16](
	0.5, 8.5, 2.5, 10.5, 12.5, 4.5, 14.5, 6.5, 3.5, 11.5, 1.5, 9.5, 15.5, 7.5, 13.5, 5.5
);

float pattern(vec2 at) {
	return LEVELS[(int(at.y) & 3) * 4 + (int(at.x) & 3)] / 16.0;
}

void fragment() {
	if (pattern(FRAGCOORD.xy) < state.x) {
		discard;
	}
	vec4 leaf = vec4(1.0);
	if (UV.x >= 0.0) {
		leaf = texture(picture, UV);
		ALPHA = leaf.a;
		ALPHA_SCISSOR_THRESHOLD = 0.45;
	}
	vec3 color = COLOR.rgb * leaf.rgb;
	ALBEDO = mix(color, color * vec3(1.9, 1.25, 0.55) + vec3(0.05, 0.015, 0.0), state.y);
	NORMAL = normalize(out_of_crown);
}
