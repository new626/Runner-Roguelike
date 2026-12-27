class_name PlayerState
extends Node
## Basisklasse für einen Zustand der Figur. Neue Zustände (z. B. Wallrun)
## kommen als weiterer Kindknoten unter Player/States dazu.

var player: Player


func enter() -> void:
	pass


func exit() -> void:
	pass


## Läuft jeden Physik-Tick vor move_and_slide().
func tick(_delta: float) -> void:
	pass
