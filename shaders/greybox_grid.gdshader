shader_type spatial;
// Raster in Weltkoordinaten: 1 m fein, 5 m kräftig. Macht Tempo und Abstände lesbar.

uniform vec3 base_color : source_color = vec3(0.42, 0.45, 0.5);
uniform vec3 line_color : source_color = vec3(0.75, 0.8, 0.88);

varying vec3 world_position;
varying vec3 world_normal;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

float grid(vec2 p, float cell, float width) {
	vec2 q = p / cell;
	vec2 distance_to_line = abs(fract(q - 0.5) - 0.5) * cell;
	vec2 blur = fwidth(p);
	vec2 line = 1.0 - smoothstep(vec2(width), vec2(width) + blur, distance_to_line);
	// Linien ausblenden, sobald sie feiner als ein Pixel würden.
	line *= clamp(cell * 0.25 / max(blur, vec2(0.0001)), 0.0, 1.0);
	return max(line.x, line.y);
}

void fragment() {
	vec3 n = abs(world_normal);
	vec2 p = world_position.xz;
	if (n.x > 0.5) {
		p = world_position.zy;
	} else if (n.z > 0.5) {
		p = world_position.xy;
	}
	float amount = max(grid(p, 1.0, 0.012) * 0.25, grid(p, 5.0, 0.04) * 0.8);
	ALBEDO = mix(base_color, line_color, amount);
	ROUGHNESS = 0.9;
}
