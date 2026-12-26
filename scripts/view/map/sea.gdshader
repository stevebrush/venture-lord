shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx;

uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform sampler2D beds : repeat_disable, filter_linear;
uniform float size = 96.0;

global uniform float season_ice;

varying vec2 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	vec3 bed = texture(beds, (at + 1.0) / (size + 1.0)).rgb;
	float deep = bed.r;
	float river = smoothstep(0.0, 0.5, bed.g);
	vec2 slow = vec2(TIME * 0.012, TIME * 0.007);
	float a = texture(noise, at * 0.16 + slow).r;
	float b = texture(noise, at * 0.27 - slow * 1.4).r;
	float waves = a + b - 1.0;
	float glint = smoothstep(0.20, 0.36, texture(noise, at * vec2(0.5, 0.95) + slow * 3.0).r - 0.5 + waves * 0.35);

	vec3 color = mix(vec3(0.155, 0.30, 0.30), vec3(0.035, 0.115, 0.165), smoothstep(0.1, 0.95, deep));
	color = mix(color, color * vec3(1.02, 0.92, 0.72), river * 0.75);  // Brown with silt.
	color += waves * 0.045 + glint * 0.07;

	// Surf runs up the beach and back.
	float beat = sin(TIME * 0.9 + a * 5.0) * 0.022;
	float surf = 1.0 - smoothstep(0.0, 0.07, abs(deep - 0.155 - beat) - b * 0.02);
	surf *= smoothstep(0.42, 0.6, texture(noise, at * 0.35 + slow * 2.0).r + 0.1);
	surf *= 1.0 - river * 0.72;
	color = mix(color, vec3(0.80, 0.86, 0.84), surf * 0.5);

	// A ford is clear over pale gravel, and breaks white where it runs over the stones, so that it is plain where people cross.
	float ford = smoothstep(0.15, 0.7, bed.b + (b - 0.5) * 0.3);
	float broken = smoothstep(0.54, 0.66, texture(noise, at * vec2(0.62, 0.62) + slow * 4.0).r + waves * 0.12);
	color = mix(color, vec3(0.42, 0.40, 0.29) + waves * 0.05, ford * 0.66);
	color = mix(color, vec3(0.80, 0.85, 0.82), ford * broken * 0.6);

	// In a hard frost it freezes along the shore, and well out from the banks of a river.
	float reach = mix(0.26, 0.52, river) * season_ice;
	float ice = 1.0 - smoothstep(reach * 0.75, reach + 0.02, deep + (texture(noise, at * 0.31).r - 0.5) * 0.30);
	ice *= smoothstep(0.0, 0.25, season_ice);
	float cracks = smoothstep(0.03, 0.0, abs(texture(noise, at * 0.6).r - 0.5));
	color = mix(color, vec3(0.56, 0.67, 0.74) - cracks * 0.18, ice * 0.88);

	ALBEDO = color;
	ALPHA = clamp(mix(0.45 + deep * 1.1, 0.30 + broken * 0.35, ford) + surf * 0.4 + ice * 0.5, 0.0, 0.97);
	ROUGHNESS = mix(0.32, 0.6, ice);
	SPECULAR = 0.35;
	NORMAL_MAP = vec3(0.5 + (a - 0.5) * 0.35, 0.5 + (b - 0.5) * 0.35, 1.0);
}
