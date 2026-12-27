// Comic-Konturen für die Umgebung aus Tiefe und Normalen. Flächen mit Rauheit 1 (Figuren, Leuchten) bleiben frei. Liegt auf einem QuadMesh (2 x 2) im Bild der Kamera.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, depth_test_disabled, fog_disabled, shadows_disabled;
#include "world_bend.gdshaderinc"
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform sampler2D normal_tex : hint_normal_roughness_texture, filter_nearest;
uniform vec3 ink : source_color = vec3(0.02, 0.02, 0.045);
uniform float width = 1.3;
uniform float fade_start = 25.0;
uniform float fade_end = 120.0;
uniform float mist_top = -4.0; // darunter verschluckt der Bodennebel die Linien
uniform float mist_bottom = -11.0;

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

float depth_at(vec2 uv, mat4 inv) {
	vec4 v = inv * vec4(uv * 2.0 - 1.0, texture(depth_tex, uv).r, 1.0);
	return -v.z / v.w;
}

// 1 bei gemauerten Flächen, 0 bei Rauheit 1.
float wants_ink(float roughness) {
	return 1.0 - step(0.93, roughness);
}

void fragment() {
	vec2 px = width / VIEWPORT_SIZE * (VIEWPORT_SIZE.y / 900.0);
	float d = depth_at(SCREEN_UV, INV_PROJECTION_MATRIX);
	vec4 here = texture(normal_tex, SCREEN_UV);
	vec3 n = here.xyz * 2.0 - 1.0;
	float inked = wants_ink(here.a);
	float nearest = d;
	float kink = 0.0;
	float turn = 0.0;
	for (int i = 0; i < 2; i++) {
		vec2 o = i == 0 ? vec2(px.x, 0.0) : vec2(0.0, px.y);
		float a = depth_at(SCREEN_UV + o, INV_PROJECTION_MATRIX);
		float b = depth_at(SCREEN_UV - o, INV_PROJECTION_MATRIX);
		nearest = min(nearest, min(a, b));
		inked = min(inked, min(wants_ink(texture(normal_tex, SCREEN_UV + o).a), wants_ink(texture(normal_tex, SCREEN_UV - o).a)));
		// 1/Tiefe ist auf ebenen Flächen linear, deshalb gibt es dort keine falschen Linien.
		kink = max(kink, abs(1.0 / a + 1.0 / b - 2.0 / d) * d);
		turn = max(turn, 1.0 - dot(n, normalize(texture(normal_tex, SCREEN_UV + o).xyz * 2.0 - 1.0)));
	}
	float line = max(smoothstep(0.03, 0.07, kink), smoothstep(0.25, 0.45, turn) * 0.85);
	vec4 at = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, texture(depth_tex, SCREEN_UV).r, 1.0);
	float world_y = flat_height((INV_VIEW_MATRIX * vec4(at.xyz / at.w, 1.0)).xyz);
	line *= smoothstep(mist_bottom, mist_top, world_y) * inked;
	ALBEDO = ink;
	ALPHA = line * (1.0 - smoothstep(fade_start, fade_end, nearest) * 0.92);
}
