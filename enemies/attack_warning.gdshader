// Fächer am Boden: UV.x läuft von der Mitte nach außen, UV.y von Rand zu Rand.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform vec3 color : source_color = vec3(1.0, 0.06, 0.16);
uniform float fill : hint_range(0.0, 1.0) = 0.0;
uniform float locked : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	float rim = smoothstep(0.95, 0.97, UV.x) + smoothstep(0.03, 0.015, min(UV.y, 1.0 - UV.y)) * step(0.1, UV.x);
	float inside = 1.0 - step(fill, UV.x);
	float front = smoothstep(0.06, 0.0, abs(UV.x - fill)) * step(0.01, fill);
	ALBEDO = color * (0.05 + 0.16 * inside + 0.5 * front + 0.6 * clamp(rim, 0.0, 1.0)) * (1.0 + 1.1 * locked);
}
