// Leuchtendes Nachbild für den Dash: Ränder hell, Mitte durchscheinend.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled;
uniform vec3 color : source_color = vec3(0.10, 0.65, 1.0);
uniform float strength = 1.0;

void fragment() {
	float edge = 1.0 - clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0);
	ALBEDO = color * (0.25 + 1.8 * edge * edge);
	ALPHA = strength * 0.6;
}
