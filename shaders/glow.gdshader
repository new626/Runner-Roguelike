// Leuchtende Flächen der Burg: Runen, Flammen, Fenster. Biegen sich mit der Welt.
shader_type spatial;
render_mode unshaded, cull_disabled;
#include "world_bend.gdshaderinc"
#include "castle_fog.gdshaderinc"
uniform vec3 color : source_color = vec3(1.0);
varying float height;

void vertex() {
	height = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
	bend_vertex(VERTEX, NORMAL, MODEL_MATRIX, IN_SHADOW_PASS);
}

void fragment() {
	ALBEDO = color;
	ROUGHNESS = 1.0;
	FOG = castle_fog(length(VERTEX), height);
}
