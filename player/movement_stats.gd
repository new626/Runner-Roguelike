class_name MovementStats
extends Resource
## Alle Stellschrauben für die Bewegung. Werte im Inspector an
## player/movement_stats.tres ändern.

@export_group("Laufen")
@export var run_speed := 11.0
@export var ground_acceleration := 90.0
@export var ground_friction := 80.0
@export var air_acceleration := 45.0
## Wie schnell sich die Figur in Laufrichtung dreht (höher = direkter).
@export var turn_speed := 16.0

@export_group("Sprung")
@export var jump_velocity := 11.5
@export var double_jump_velocity := 10.5
@export var air_jumps := 1
@export var rise_gravity := 32.0
@export var fall_gravity := 38.0
@export var max_fall_speed := 38.0
## Anteil des Tempos nach oben, der bleibt, wenn die Taste früh losgelassen wird.
@export_range(0.0, 1.0) var jump_cut := 0.5
@export var coyote_time := 0.1
@export var jump_buffer := 0.12

@export_group("Wallrun")
@export var wall_run_duration := 0.95
## Unter diesem Tempo bleibt die Figur nicht an der Wand.
@export var wall_run_min_speed := 6.0
@export var wall_run_lift := 3.5
@export var wall_run_gravity := 7.0
@export var wall_jump_push := 8.0
## So lange nach dem Abstoßen lenkt die Eingabe nur schwach.
@export var wall_jump_lock := 0.22

@export_group("Rutschen")
@export var slide_speed := 14.0
@export var slide_friction := 7.0
@export var slide_duration := 0.7
@export var slide_cooldown := 0.2
## Unter diesem Tempo startet kein Rutschen.
@export var slide_min_speed := 5.0
## Tempo unter einer Decke, wenn der Schwung aufgebraucht ist.
@export var crawl_speed := 6.0

@export_group("Schwung")
## Tempo-Zuwachs je gelungenem Move, 0.04 heißt 4 %.
@export var momentum_step := 0.04
@export var momentum_max := 0.25
## So viele Sekunden bleibt der Schwung ohne neuen Move voll erhalten.
@export var momentum_hold := 2.5
## Danach verlorener Anteil je Sekunde.
@export var momentum_fade := 0.06

@export_group("Dash")
@export var dash_speed := 26.0
@export var dash_duration := 0.18
@export var dash_cooldown := 0.45
@export var dash_invulnerability := 0.15
@export var air_dashes := 1
