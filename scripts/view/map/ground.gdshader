shader_type spatial;
render_mode diffuse_lambert, specular_disabled;

uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform sampler2D kinds : repeat_disable, filter_linear;
uniform float size = 96.0;
uniform float grid = 0.0;  // How strongly the edges of tiles are drawn.

varying vec3 at;
varying vec3 up;

void vertex() {
	at = VERTEX;
	up = NORMAL;
}

void fragment() {
	vec2 p = at.xz;
	float broad = texture(noise, p * 0.021).r;
	float patchy = texture(noise, p * 0.09 + 0.3).r;
	float fine = texture(noise, p * 0.47).r;
	float grain = texture(noise, p * 1.9).r;

	// Wander off the grid, so that shores and marshes don't have square edges.
	vec2 warp = vec2(texture(noise, p * 0.13).r, texture(noise, p * 0.13 + 0.5).r) - 0.5;
	vec4 kind = texture(kinds, (p + 0.5 + warp * 1.5) / size);
	kind = smoothstep(0.32, 0.68, kind + (fine - 0.5) * 0.35);

	vec3 grass = mix(vec3(0.135, 0.195, 0.065), vec3(0.205, 0.245, 0.090), smoothstep(0.25, 0.75, broad));
	grass = mix(grass, vec3(0.275, 0.265, 0.125), smoothstep(0.55, 0.8, patchy) * 0.6);
	grass *= 0.72 + fine * 0.34 + grain * 0.24;
	grass += vec3(0.03, 0.025, 0.005) * smoothstep(0.0, 3.5, at.y);

	vec3 sand = vec3(0.50, 0.405, 0.255) * (0.84 + fine * 0.16 + grain * 0.18);
	sand = mix(sand * vec3(0.60, 0.58, 0.55), sand, smoothstep(-0.2, 0.02, at.y));  // Wet.
	vec3 marsh = mix(vec3(0.115, 0.125, 0.062), vec3(0.185, 0.185, 0.090), fine);
	float pools = smoothstep(0.52, 0.60, patchy * 0.6 + fine * 0.4);
	marsh = mix(marsh, vec3(0.055, 0.080, 0.078), pools);
	vec3 hollow = mix(vec3(0.085, 0.185, 0.055), vec3(0.145, 0.255, 0.075), fine) * (0.8 + grain * 0.35);
	vec3 dark = mix(vec3(0.115, 0.085, 0.05), vec3(0.19, 0.145, 0.08), fine) * (0.75 + grain * 0.45);

	vec3 color = grass;
	color = mix(color, hollow, kind.b);
	color = mix(color, dark, kind.a * 0.92);
	color = mix(color, marsh, kind.g);
	color = mix(color, sand, kind.r);

	// Bare earth and stone where it is too steep for anything to grow.
	float lean = normalize(up).y;
	float layers = texture(noise, vec2(at.y * 0.55 + broad * 0.3, (p.x + p.y) * 0.035)).r;
	vec3 bank = mix(vec3(0.215, 0.150, 0.092), vec3(0.385, 0.300, 0.200), layers) * (0.65 + grain * 0.6);
	float steep = 1.0 - smoothstep(0.76, 0.85, lean + (fine - 0.5) * 0.10);
	color = mix(color, bank, steep);

	vec2 to_edge = abs(fract(p + 0.5) - 0.5);
	float wide = max(0.018, length(fwidth(p)) * 0.6);  // At least a pixel, however far off.
	float line = 1.0 - smoothstep(wide * 0.7, wide * 1.4, 0.5 - max(to_edge.x, to_edge.y));
	color = mix(color, color * 0.4, line * grid);

	ALBEDO = color;
	ROUGHNESS = mix(1.0, 0.35, pools * kind.g);
}
