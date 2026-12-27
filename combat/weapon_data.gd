class_name WeaponData
extends Resource
## Eine Waffe der Heldin: Aussehen, Haltung und Kombo. Eine Waffe = eine .tres-Datei.

@export var display_name := ""
## Szene für die rechte Hand. Leer = das Katana, das schon zur Figur gehört.
@export var model: PackedScene
@export var idle_clip := &"idle"
@export var combo: Array[AttackData]
@export_group("Klingenspur")
## Anfang und Ende der Spur, vom Ursprung der Waffe aus.
@export var trail_base := Vector3(0.07, -0.03, -0.30)
@export var trail_tip := Vector3(0.015, -0.03, -0.875)
