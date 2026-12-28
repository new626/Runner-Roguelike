class_name RuneButton
extends Button
## Menüpunkt. Der ausgewählte leuchtet zwischen zwei Runensternen.
## Die Maus setzt den Fokus, damit nie zwei Punkte zugleich leuchten.

const STAR := preload("res://ui/art/runenstern.png")
const STAR_SIZE := Vector2(23, 28)
const STAR_GAP := 28.0


func _ready() -> void:
	mouse_entered.connect(grab_focus)


func _draw() -> void:
	if not has_focus():
		return
	var text_width := get_theme_font(&"font").get_string_size(
			text, HORIZONTAL_ALIGNMENT_LEFT, -1, get_theme_font_size(&"font_size")).x
	for side: float in [-1.0, 1.0]:
		var center := size * 0.5 + Vector2(side * (text_width * 0.5 + STAR_GAP), 0)
		draw_texture_rect(STAR, Rect2(center - STAR_SIZE * 0.5, STAR_SIZE), false)
