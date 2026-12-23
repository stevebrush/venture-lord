shader_type spatial;
render_mode unshaded, shadows_disabled;

// Rings on the water over a shoal, with the fish circling under them.
uniform float fish = 1.0;  // From 0 for none to 1 for as many as there can be.
uniform float shown = 6.0;  // At a spot that is full.
uniform float start = 0.0;
uniform float run = 0.0;  // 1 while the sturgeon run, and the water boils with them.

float chance(float seed) {
	return fract(sin(seed * 91.17 + start * 13.0) * 43758.5);
}

void fragment() {
	vec2 at = UV * 2.0 - 1.0;
	float far = length(at);
	float turn = atan(at.y, at.x);
	float rings = 0.0;
	for (int i = 0; i < 3; i++) {
		float grown = fract(TIME * 0.16 + start + float(i) / 3.0);
		float line = 1.0 - smoothstep(0.0, 0.028, abs(far - 0.15 - grown * 0.8));
		rings += line * (1.0 - grown) * smoothstep(-0.55, 0.1, sin(turn * 4.0 + float(i) * 2.0));
	}
	float dark = 0.0;
	float count = ceil(fish * shown - 0.3);
	for (float i = 0.0; i < count; i += 1.0) {
		float reach = mod(i, 2.0) < 1.0 ? 0.50 : 0.28;
		float angle = TAU * i / max(count, 1.0) + TIME * 0.5 + start;
		vec2 spot = at - vec2(cos(angle), sin(angle)) * reach;
		vec2 ahead = vec2(-sin(angle), cos(angle));
		vec2 part = vec2(dot(spot, ahead), dot(spot, vec2(ahead.y, -ahead.x)));
		float body = length(part / vec2(0.10, 0.035));
		dark = max(dark, 1.0 - smoothstep(0.8, 1.15, body));
	}
	// Splashes, here and there: a burst of white, and a ring that spreads from it.
	float foam = 0.0;
	if (run > 0.5) {
		for (int i = 0; i < 7; i++) {
			float clock = TIME * 0.75 + chance(float(i)) * 5.0;
			float part = fract(clock);
			float seed = floor(clock) + float(i) * 17.0;
			float angle = TAU * chance(seed);
			vec2 off = at - vec2(cos(angle), sin(angle)) * 0.72 * sqrt(chance(seed + 5.0));
			float ragged = 1.0 + 0.35 * sin(atan(off.y, off.x) * 7.0 + seed);
			float burst = (1.0 - smoothstep(0.03, 0.11, length(off) * ragged)) * (1.0 - smoothstep(0.1, 0.55, part));
			float ring = (1.0 - smoothstep(0.0, 0.035, abs(length(off) - 0.05 - part * 0.22))) * (1.0 - part);
			foam = max(foam, max(burst, ring * 0.8));
		}
	}
	ALBEDO = mix(vec3(0.70, 0.82, 0.84), vec3(0.02, 0.07, 0.10), dark * (1.0 - rings));
	ALBEDO = mix(ALBEDO, vec3(0.93, 0.97, 0.98), foam);
	ALPHA = max(max(rings * 0.85, dark * 0.60) * (fish > 0.02 ? 1.0 : 0.35), foam);
}
