class_name RuneFrame
extends MarginContainer
## Steinrahmen aus dem Eckstück, viermal gespiegelt. Die Balken treffen sich in der Mitte.
## shortcut: bis etwa 640 x 640 groß, darüber fehlt den Balken Länge, dann die Leiste dazwischensetzen.

const CORNER := preload("res://ui/art/ecke.png")
const SCALE := 0.5
## So weit ragt die Spitze über die Außenkante der Balken hinaus.
const OVERHANG := Vector2(18, 48)
const FILL := Color(0.035, 0.04, 0.075, 0.9)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size).grow(-10.0), FILL)
	var part := size * 0.5 + OVERHANG
	for flip: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
		draw_set_transform(size * (Vector2.ONE - flip) * 0.5, 0.0, flip)
		draw_texture_rect_region(CORNER, Rect2(-OVERHANG, part), Rect2(Vector2.ZERO, part / SCALE))
