class_name RuneButton
extends Button
## Menüpunkt. Die Maus setzt den Fokus, damit nie zwei Punkte zugleich leuchten.


func _ready() -> void:
	mouse_entered.connect(grab_focus)
