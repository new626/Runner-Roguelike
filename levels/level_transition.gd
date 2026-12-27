class_name LevelTransition
extends Area3D
## Schacht zur nächsten Ebene. Löst beim Durchfallen die 180°-Drehung aus.

signal entered


func _ready() -> void:
	add_to_group(&"transitions")
	body_entered.connect(func(_body: Node3D) -> void: entered.emit())
