class_name Goal
extends Area3D

signal reached


func _ready() -> void:
	add_to_group(&"goals")
	body_entered.connect(func(_body: Node3D) -> void: reached.emit())
