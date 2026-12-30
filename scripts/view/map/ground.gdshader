shader_type spatial;
render_mode diffuse_lambert, specular_disabled;

uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform sampler2D kinds : repeat_disable, filter_linear;
uniform sampler2D roads : repeat_disable, filter_linear;  // Red is road, green its logs, blue where one is planned.
uniform sampler2D ways : repeat_disable, filter_nearest;  // Red runs along x and green along z.
uniform float has_roads = 0.0;
uniform float size = 96.0;
uniform float grid = 0.0;  // How strongly the edges of tiles are drawn.

global uniform float season_faded;
global uniform float season_fresh;
global uniform float season_snow;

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
	grass = mix(grass, grass * vec3(0.95, 1.22, 0.75), season_fresh);
	vec3 straw = mix(vec3(0.225, 0.180, 0.090), vec3(0.310, 0.250, 0.130), broad);
	grass = mix(grass, straw, season_faded * (0.62 + patchy * 0.35));
	grass *= 0.72 + fine * 0.34 + grain * 0.24;
	grass += vec3(0.03, 0.025, 0.005) * smoothstep(0.0, 3.5, at.y);

	vec3 sand = vec3(0.50, 0.405, 0.255) * (0.84 + fine * 0.16 + grain * 0.18);
	sand = mix(sand * vec3(0.60, 0.58, 0.55), sand, smoothstep(-0.2, 0.02, at.y));  // Wet.
	vec3 marsh = mix(vec3(0.115, 0.125, 0.062), vec3(0.185, 0.185, 0.090), fine);
	float pools = smoothstep(0.52, 0.60, patchy * 0.6 + fine * 0.4);
	marsh = mix(marsh, vec3(0.235, 0.185, 0.100) * (0.6 + fine * 0.6), season_faded * 0.6);
	marsh = mix(marsh, vec3(0.055, 0.080, 0.078), pools);
	vec3 hollow = mix(vec3(0.085, 0.185, 0.055), vec3(0.145, 0.255, 0.075), fine) * (0.8 + grain * 0.35);
	hollow = mix(hollow, vec3(0.150, 0.190, 0.070) * (0.8 + grain * 0.35), season_faded * 0.6);  // Still the greenest.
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

	// Roads: trodden earth with ruts, and logs side by side over a marsh.
	vec3 road = vec3(0.0);
	vec2 in_cell = fract(p + 0.5) - 0.5;
	if (has_roads > 0.5) {
		road = texture(roads, (p + 0.5 + warp * 0.35) / size).rgb;
		vec2 way = texture(ways, (p + 0.5) / size).rg;
		float worn = smoothstep(0.40, 0.62, road.r + (fine - 0.5) * 0.25);
		vec3 earth = mix(vec3(0.300, 0.225, 0.135), vec3(0.420, 0.330, 0.210), fine) * (0.80 + grain * 0.35);
		vec2 off = abs(abs(in_cell) - 0.19);
		float rut = max(way.r * (1.0 - smoothstep(0.02, 0.075, off.y)), way.g * (1.0 - smoothstep(0.02, 0.075, off.x)));
		earth *= 1.0 - rut * (0.25 + patchy * 0.25);
		float along = way.g > 0.5 ? p.y : p.x;  // Each log lies across the road.
		float across = way.g > 0.5 ? in_cell.x : in_cell.y;
		float log_at = fract(along * 5.0) - 0.5;
		float number = floor(along * 5.0);
		float tone = fract(sin(number * 12.99) * 43758.5);
		vec3 logs = mix(vec3(0.200, 0.140, 0.085), vec3(0.330, 0.245, 0.155), tone) * (0.35 + 0.75 * sqrt(max(0.0, 1.0 - 4.0 * log_at * log_at))) * (0.8 + grain * 0.4);
		float ends = 1.0 - step(0.43 + tone * 0.06, abs(across));
		float is_wet = texture(roads, (p + 0.5) / size).g * texture(roads, (p + 0.5) / size).r;
		color = mix(color, earth, worn * (1.0 - smoothstep(0.35, 0.6, road.g)));
		color = mix(color, logs, step(0.5, is_wet) * ends);
		float planned = smoothstep(0.45, 0.55, road.b);
		color = mix(color, vec3(0.62, 0.54, 0.36), planned * (0.25 + 0.30 * step(0.5, fract((p.x + p.y) * 2.0))));
		road.r = worn;
	}

	// Snow lies thinnest in green hollows, where springs rise, on dark earth and in the wet of
	// a marsh, so that all three can still be told apart, and doesn't lie on banks or where the tide comes.
	float lies = season_snow * 1.7 - (1.0 - fine * 0.55 - patchy * 0.45) * 0.75;
	lies *= 1.0 - kind.g * mix(0.20, 0.95, pools);
	lies *= 1.0 - steep * 0.75;
	lies *= smoothstep(-0.15, -0.05, at.y + (fine - 0.5) * 0.06);
	float cover = smoothstep(0.05, 0.55, lies) * 0.94;
	cover *= 1.0 - kind.b * mix(0.95, 0.35, smoothstep(0.35, 0.65, fine));
	cover *= 1.0 - kind.a * mix(0.85, 0.15, smoothstep(0.35, 0.65, fine));
	cover *= 1.0 - road.r * mix(0.85, 0.35, fine);  // It is trodden away.
	color = mix(color, vec3(0.80, 0.83, 0.87) * (0.90 + fine * 0.10 + grain * 0.10), cover);

	vec2 to_edge = abs(fract(p + 0.5) - 0.5);
	float wide = max(0.018, length(fwidth(p)) * 0.6);  // At least a pixel, however far off.
	float line = 1.0 - smoothstep(wide * 0.7, wide * 1.4, 0.5 - max(to_edge.x, to_edge.y));
	color = mix(color, color * 0.4, line * grid);

	ALBEDO = color;
	ROUGHNESS = mix(1.0, 0.35, pools * kind.g);
}
