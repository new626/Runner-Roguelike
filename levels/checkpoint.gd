class_name Checkpoint
extends Area3D
## Startpunkt nach einem Sturz. Blickrichtung ist -Z des Knotens.

signal reached(checkpoint: Checkpoint)

## Fällt die Figur so weit unter den Checkpoint, wird sie zurückgesetzt.
@export var max_fall := 7.0


func _ready() -> void:
	add_to_group(&"checkpoints")
	body_entered.connect(func(_body: Node3D) -> void: reached.emit(self))
