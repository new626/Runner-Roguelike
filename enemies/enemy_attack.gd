class_name EnemyAttack
extends Resource
## Ein Angriff mit Ankündigung. Der Clip läuft bis hold_at, bleibt dort stehen, bis windup
## vorbei ist, und schlägt dann zu. Alle Clip-Zeiten in Sekunden der Animation.

@export var clip: StringName
@export var clip_start := 0.0
@export var hold_at := 0.4
@export var active_from := 0.6
@export var active_to := 0.8
@export var clip_end := 1.7
## Dauer der sichtbaren Ankündigung.
@export var windup := 0.9
@export_group("Wirkung")
@export var damage := 20
@export var knockback := 9.0
@export var hit_stop := 0.07
@export var reach := 2.8
@export_range(10.0, 170.0) var cone_angle := 60.0
@export_group("Einsatz")
@export var min_distance := 0.0
@export var max_distance := 2.6
## Tempo nach vorn vom Ende der Ankündigung bis zum Ende des Treffers.
@export var lunge_speed := 0.0
## Fernkampf: fliegt bei active_from los, reach und cone_angle zeigen dann nur die Schussbahn.
@export var projectile: PackedScene
