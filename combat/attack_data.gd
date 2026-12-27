class_name AttackData
extends Resource
## Ein Schlag der Kombo. Das Timing (Hitbox an/aus, Kombo-Fenster) steckt in
## den Keyframes der Animation, alles andere hier.

@export var animation: StringName
@export var damage := 10
@export var knockback := 7.0
@export var knockback_up := 0.0
## Tempo nach vorn während des Schlags.
@export var advance_speed := 6.0
@export_group("Kegel-Hitbox")
@export var reach := 2.8
@export_range(10.0, 170.0) var cone_angle := 100.0
@export_group("Treffergefühl")
## Hit-Stop in Sekunden (Briefing: 0,05 bis 0,08).
@export var hit_stop := 0.05
@export var screen_shake := 0.15
