class_name Goal
extends Area3D

signal reached

@export_multiline var message := "Ende der Teststrecke\nR startet neu"
## Szene, in die das Ziel führt. Leer = `home_scene` des Levels, sonst nur die Nachricht.
@export_file("*.tscn") var next_scene := ""


func _ready() -> void:
	add_to_group(&"goals")
	body_entered.connect(func(_body: Node3D) -> void: reached.emit())
