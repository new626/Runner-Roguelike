// Inverted Hull. Vertexfarbe Rot = Linienstärke (0 schaltet sie ab, z. B. an den Augen).
shader_type spatial;
render_mode cull_front, unshaded, shadows_disabled;
#include "world_bend.gdshaderinc"
uniform vec4 color : source_color = vec4(0.025, 0.02, 0.05, 1.0);
uniform float width = 0.0030;

void vertex() {
	float dist = -(MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).z;
	VERTEX += normalize(NORMAL) * width * COLOR.r * clamp(dist * 0.45, 0.35, 3.0);
	bend_vertex(VERTEX, NORMAL, MODEL_MATRIX, IN_SHADOW_PASS);
}

void fragment() {
	ALBEDO = color.rgb;
	if (COLOR.r < 0.02) discard;
}
