// Dachfläche: dunkle Platten, nasser Glanz und Leuchtlinien an den Rändern (halbe Breite in half_width).
shader_type spatial;
uniform vec3 base : source_color = vec3(0.10, 0.10, 0.20);
uniform vec3 line_color : source_color = vec3(0.10, 0.80, 1.0);
uniform float half_width = 4.0;
varying vec3 world;
varying vec3 n;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	n = NORMAL;
}

void fragment() {
	vec2 p = world.xz / 2.0;
	vec2 g = abs(fract(p) - 0.5);
	vec2 aa = fwidth(p) + 0.002;
	float seam = max(smoothstep(0.485 - aa.x, 0.49, g.x), smoothstep(0.485 - aa.y, 0.49, g.y));
	float tile = fract(sin(dot(floor(p + 0.0), vec2(12.9, 78.2))) * 43758.5);
	vec3 c = base * (0.8 + 0.4 * tile) * (1.0 - 0.55 * seam);
	float edge = abs(abs(world.x) - (half_width - 0.35));
	float w = fwidth(world.x);
	float strip = 1.0 - smoothstep(0.05, 0.07 + w, edge);
	float halo = exp(-edge * 2.2) * 0.22;
	float top = step(0.5, n.y);
	ALBEDO = c;
	EMISSION = line_color * (strip * 2.4 + halo) * top;
	ROUGHNESS = 0.35 + 0.4 * tile;
	SPECULAR = 0.6;
}
