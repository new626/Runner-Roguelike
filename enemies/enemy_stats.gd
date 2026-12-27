class_name EnemyStats
extends Resource
## Werte eines Nahkämpfers. Ein Gegner = eine .tres-Datei.

@export var max_health := 120
## So viel Schaden kurz hintereinander bringt ihn ins Wanken und bricht seinen Angriff ab.
## Runensplitter, die er beim ersten Sieg je Lauf hinterlässt.
@export var shards := 1
@export var poise := 40
@export var poise_recovery := 12.0
@export var stagger_time := 0.9
## Liegt schlafend im Boden und steigt auf. Sonst steht er sichtbar als Wache da.
@export var buried := true
@export var rise_speed := 1.3
## Zieht im Kampf die Kamera auf sich. Aus für schwache Gegner an der Laufstrecke.
@export var draws_camera := true
@export_group("Bewegung")
@export var walk_speed := 2.2
@export var run_speed := 6.5
## Ab diesem Abstand rennt er.
@export var run_distance := 5.0
@export var turn_speed := 5.0
## Näher geht er nicht heran.
@export var keep_distance := 1.6
## So nah muss die Figur kommen, damit er erwacht, und so weit weg gibt er auf.
@export var wake_distance := 9.0
@export var leash_distance := 28.0
@export_group("Angriff")
@export var attacks: Array[EnemyAttack]
## So lange vor dem Schlag steht seine Richtung fest und der Fächer leuchtet auf. Ab dann hilft Ausweichen.
@export var aim_lock := 0.4
@export var pause_min := 0.5
@export var pause_max := 1.2
## Bis zu so viele Schläge in einer Folge. Die Länge ist zufällig, damit man nicht zu früh kontert.
@export var combo_max := 1
## Kürzere Ankündigung für den zweiten und jeden weiteren Schlag.
@export var combo_windup := 0.5
