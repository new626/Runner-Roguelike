extends Node3D
## Hängt die Gänge der Reihe nach aneinander, jeder beginnt am Ausgang des vorigen.


func _ready() -> void:
	var next := Transform3D.IDENTITY
	for gang: KerkerGang in find_children("Gang*", "", false):
		gang.transform = next
		next *= gang.exit_transform()
