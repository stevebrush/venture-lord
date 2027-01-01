shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled;

// Clumps of leaves are drawn on flat cards. Normals point out from the middle of
// the tree rather than off the card, so the whole crown is lit as one round thing.
// A card has UVs from 0 to 1. Anything solid, such as a trunk, has them below 0, and
// the dark middle of a crown is solid too, but half see-through in its color.
uniform sampler2D picture : source_color, repeat_disable, filter_linear_mipmap;
uniform sampler2D twigs : source_color, repeat_disable, filter_linear_mipmap;  // What the leaves grow on.
uniform bool is_evergreen = false;
uniform bool is_grass = false;

uniform sampler2D explored : repeat_disable, filter_linear;
uniform float size = 160.0;

global uniform float season_turned;
global uniform float season_fallen;
global uniform float season_faded;
global uniform float season_fresh;
global uniform float season_snow;

varying vec3 out_of_crown;
varying flat float marked;  // How brightly.
varying flat float parted;  // It stands before the building that is chosen.
varying flat vec3 autumn;  // What this tree turns to, and
varying flat float turned;  // how far it has: no two are quite in step.
varying flat float fallen;
varying float snowy;

float chance(vec2 at) {
	return fract(sin(dot(at, vec2(12.9898, 78.233))) * 43758.5453);
}

void vertex() {
	vec3 place = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float sway = sin(TIME * 1.1 + place.x * 0.7 + place.z * 0.9) + 0.5 * sin(TIME * 2.3 + VERTEX.y * 3.0 + place.x);
	VERTEX.x += sway * 0.010 * VERTEX.y * VERTEX.y;
	if (!is_grass) {
		VERTEX.x += INSTANCE_CUSTOM.z * VERTEX.y;  // Somebody's axe has just struck it.
	}
	marked = INSTANCE_CUSTOM.x;
	parted = is_grass ? 0.0 : INSTANCE_CUSTOM.y;
	turned = 0.0;
	fallen = 0.0;
	autumn = vec3(0.0);
	if (!is_evergreen && !is_grass) {
		float late = chance(floor(place.xz)) * 0.4;
		turned = smoothstep(late, late + 0.6, season_turned);
		fallen = smoothstep(late, late + 0.6, season_fallen);
		float kind = chance(floor(place.zx) + 7.0);
		autumn = kind < 0.35 ? vec3(0.36, 0.165, 0.055) : (kind < 0.62 ? vec3(0.50, 0.235, 0.050) : (kind < 0.85 ? vec3(0.54, 0.375, 0.075) : vec3(0.40, 0.085, 0.045)));
		if (COLOR.a < 0.75 && fallen > 0.3) {
			VERTEX = vec3(0.0, 0.5, 0.0);  // The middle of a crown, once light comes through it.
		}
	}
	if (is_grass) {
		VERTEX.y *= 1.0 - 0.75 * season_snow;
	}
	if (textureLod(explored, (place.xz + 0.5) / size, 0.0).r < 0.72) {
		VERTEX = vec3(0.0);  // Nobody has seen it yet.
	}
	snowy = smoothstep(0.15, 0.95, NORMAL.y) * season_snow;
	out_of_crown = normalize((MODELVIEW_NORMAL_MATRIX * NORMAL));
}

void fragment() {
	if (parted > 0.5 && int(FRAGCOORD.x + FRAGCOORD.y) % 2 > 0) {
		discard;  // Every other dot, which lets the eye through.
	}
	vec3 color = COLOR.rgb;
	float snow = snowy;
	if (UV.x >= 0.0) {
		vec4 leaf = texture(picture, UV);
		float has_fallen = step(chance(floor(UV * 18.0) + floor(COLOR.rg * 90.0)), fallen);
		vec4 twig = texture(twigs, UV);
		float light = dot(COLOR.rgb, vec3(0.30, 0.59, 0.11)) * 3.6;
		vec3 leafy = mix(COLOR.rgb, COLOR.rgb * vec3(1.12, 1.30, 0.75), season_fresh);
		leafy = mix(leafy, autumn * light, turned) * leaf.rgb;
		vec3 woody = vec3(0.175, 0.128, 0.088) * (0.55 + light * 0.45);
		color = mix(leafy, woody, has_fallen);
		ALPHA = mix(leaf.a, twig.a * step(0.45, chance(floor(COLOR.rg * 90.0))), has_fallen);
		ALPHA_SCISSOR_THRESHOLD = 0.45;
		snow *= is_evergreen ? 0.35 + 0.45 * leaf.g : mix(0.80, 0.55, has_fallen);
	} else if (is_grass) {
		color = mix(color, color * vec3(0.95, 1.22, 0.70), season_fresh);
		color = mix(color, vec3(0.34, 0.275, 0.145) * dot(COLOR.rgb, vec3(1.35)), season_faded * 0.85);
	}
	color = mix(color, vec3(0.82, 0.85, 0.89), clamp(snow, 0.0, 1.0));
	ALBEDO = mix(color, color * vec3(1.9, 1.25, 0.55) + vec3(0.05, 0.015, 0.0), marked);
	NORMAL = normalize(out_of_crown);
}
