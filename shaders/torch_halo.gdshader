// Weicher Lichtschein um eine Fackel, zur Kamera gedreht und leicht flackernd.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
#include "world_bend.gdshaderinc"
#include "castle_fog.gdshaderinc"
uniform vec3 color : source_color = vec3(1.0, 0.45, 0.14);
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform float size = 1.5;

void vertex() {
	vec3 center = MODEL_MATRIX[3].xyz;
	float flicker = 0.92 + 0.08 * sin(TIME * 11.0 + center.x * 7.0 + center.z * 3.0) * sin(TIME * 6.3 + center.z);
	vec3 up = vec3(0.0);
	bend_vertex(up, NORMAL, MODEL_MATRIX, false);
	vec3 at = (MODEL_MATRIX * vec4(up, 1.0)).xyz + (INV_VIEW_MATRIX[0].xyz * VERTEX.x + INV_VIEW_MATRIX[1].xyz * VERTEX.y) * size * flicker;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(at, 1.0)).xyz;
}

void fragment() {
	float r = length(UV * 2.0 - 1.0);
	float glow = pow(max(1.0 - r, 0.0), 2.4);
	vec4 behind = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, texture(depth_tex, SCREEN_UV).r, 1.0);
	glow *= clamp((VERTEX.z - behind.z / behind.w) / 0.5 + 0.6, 0.0, 1.0);
	float haze = castle_fog(length(VERTEX), 0.0).a;
	ALBEDO = color * glow * 0.55 * (1.0 - haze);
	FOG = vec4(0.0);
}
