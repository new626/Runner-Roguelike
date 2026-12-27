class_name LevelTransition
extends Area3D
## Schacht zur nächsten Ebene. Löst beim Durchfallen die Drehung aus.

signal entered(turn_degrees: int)

@export_enum("Zurück:180", "Links:90", "Rechts:-90") var turn_degrees := 180


func _ready() -> void:
	add_to_group(&"transitions")
	body_entered.connect(func(_body: Node3D) -> void: entered.emit(turn_degrees))
