extends Node3D
## Hängt alle Kinder mit exit_transform() der Reihe nach aneinander, jedes beginnt am Ausgang des vorigen.


func _ready() -> void:
	var next := Transform3D.IDENTITY
	for piece: Node3D in get_children():
		if piece.has_method(&"exit_transform"):
			piece.transform = next
			next *= piece.exit_transform()
