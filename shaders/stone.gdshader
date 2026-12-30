// Stein im Anime-Look mit drei Lichtstufen: gemalte Texturen in Weltkoordinaten oder, bei painted = 0, gerechnete Blöcke mit Fugen.
shader_type spatial;
#include "world_bend.gdshaderinc"
#include "castle_fog.gdshaderinc"
uniform vec3 base : source_color = vec3(0.30, 0.31, 0.38);
uniform vec3 shade : source_color = vec3(0.33, 0.32, 0.47);
uniform vec2 block = vec2(1.5, 0.72);
uniform float seam_width = 0.035;
uniform float variation = 0.30;
uniform float moss = 0.35;
uniform vec3 moss_color : source_color = vec3(0.17, 0.24, 0.17);
uniform float painted : hint_range(0.0, 1.0) = 0.0;
uniform sampler2D wall_tex : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D floor_tex : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform float tile_size = 6.5; // Meter je Kachel
varying vec3 world;
varying vec3 world_normal;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(0.0, 1.0, fract(p));
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(mat3(MODEL_MATRIX) * NORMAL);
	bend_vertex(VERTEX, NORMAL, MODEL_MATRIX, IN_SHADOW_PASS);
}

void fragment() {
	vec3 a = abs(world_normal);
	vec2 p = a.y > 0.75 ? world.xz : (a.x > a.z ? world.zy : world.xy);
	vec2 size = a.y > 0.75 ? vec2(block.x * 1.1, block.x * 1.1) : block;
	p += (vec2(noise(p * 0.9), noise(p * 0.9 + 17.0)) - 0.5) * 0.16; // handgezeichnet statt Lineal
	float row = floor(p.y / size.y);
	vec2 q = vec2(p.x / size.x + 0.5 * mod(row, 2.0) + hash(vec2(row, 3.0)) * 0.3, p.y / size.y);
	vec2 cell = floor(q);
	vec2 f = fract(q);
	vec2 to_edge = min(f, 1.0 - f) * size;
	float edge = min(to_edge.x, to_edge.y);
	float aa = fwidth(p.x) + fwidth(p.y);
	float seam = (1.0 - smoothstep(seam_width, seam_width + aa + 0.01, edge)) * clamp(0.09 / (aa + 0.02), 0.0, 1.0);
	float tone = floor(hash(cell) * 4.0) / 3.0 - 0.5;
	float brush = noise(p * vec2(2.0, 5.0)) - 0.5;
	vec3 c = base * (1.0 + variation * tone + 0.16 * brush);
	c *= mix(1.0, 1.28, (1.0 - smoothstep(0.03, 0.07, abs(size.y * (1.0 - f.y) - seam_width - 0.05))) * step(a.y, 0.75) * (1.0 - seam));
	float green = smoothstep(0.52, 0.60, noise(p * 0.55) * 0.75 + noise(p * 2.3) * 0.25) * moss;
	if (painted > 0.0) {
		vec2 uv = vec2(p.x, a.y > 0.75 ? p.y : -p.y) / tile_size;
		vec3 paint = a.y > 0.75 ? texture(floor_tex, uv).rgb : texture(wall_tex, uv).rgb;
		// Geteilt durch den Mittelwert der Textur, damit base den Farbton bestimmt.
		vec3 middle = a.y > 0.75 ? textureLod(floor_tex, uv, 12.0).rgb : textureLod(wall_tex, uv, 12.0).rgb;
		// Weniger Kontrast als gemalt, damit sich Figuren abheben, und nach hinten noch ruhiger.
		float contrast = mix(0.72, 0.38, smoothstep(8.0, 45.0, -VERTEX.z));
		c = mix(c, base * mix(vec3(1.0), paint / max(middle, vec3(0.02)), contrast) * (1.0 + 0.2 * brush), painted);
		seam *= 1.0 - painted;
	}
	c = mix(c, moss_color * (0.8 + 0.5 * brush), green);
	ALBEDO = c * (1.0 - 0.72 * seam);
	ROUGHNESS = 0.8; // unter 1 heißt für ink_lines.gdshader: hier Konturen ziehen
	SPECULAR = 0.0;
	FOG = castle_fog(length(VERTEX), world.y);
}

void light() {
	float half_lambert = dot(NORMAL, LIGHT) * 0.5 + 0.5;
	vec3 c = LIGHT_COLOR / PI;
	if (LIGHT_IS_DIRECTIONAL) {
		float lit = smoothstep(0.54, 0.57, half_lambert) * smoothstep(0.3, 0.6, bend_shadow(ATTENUATION, world));
		// Wolken ziehen vor dem Mond vorbei.
		lit *= mix(0.45, 1.0, smoothstep(0.36, 0.52, noise(world.xz * 0.045 + TIME * vec2(0.05, 0.03))));
		float bright = smoothstep(0.80, 0.83, half_lambert) * lit;
		DIFFUSE_LIGHT += c * mix(shade, vec3(0.86), lit) + c * 0.22 * bright;
	} else {
		float reach = ATTENUATION * smoothstep(0.42, 0.55, half_lambert);
		DIFFUSE_LIGHT += c * reach;
	}
}
