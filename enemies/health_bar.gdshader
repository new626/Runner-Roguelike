// Lebensbalken, der immer zur Kamera zeigt.
shader_type spatial;
render_mode unshaded, depth_test_disabled, shadows_disabled, fog_disabled;
uniform float fill : hint_range(0.0, 1.0) = 1.0;
uniform vec3 color : source_color = vec3(0.85, 0.06, 0.14);

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

void fragment() {
	vec2 border = step(vec2(0.015, 0.14), UV) * step(UV, vec2(0.985, 0.86));
	ALBEDO = border.x * border.y * mix(vec3(0.05, 0.04, 0.07), color, step(UV.x, fill));
}
