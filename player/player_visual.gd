class_name PlayerVisual
extends Node3D
## Zeigt den Zustand der Figur: wählt die Bewegung, neigt den Körper in Kurven,
## schaltet Klingenspur, Staub und Dash-Nachbilder.

const GHOST_INTERVAL := 0.045
const GHOST_FADE := 0.25
## Sekunden, bis eine Waffe zum Schlag von der Schulter ist und danach wieder darauf.
const UNSHOULDER_TIME := 0.08
const SHOULDER_TIME := 0.25
## Schlag -> Bewegung, Einstieg in Sekunden und Tempo. So liegt der schnellste
## Moment der Klinge im Trefferfenster der Angriffs-Animation.
const ATTACKS := {
	&"slash_1": [&"attack_1", 0.0, 1.6],
	&"slash_2": [&"attack_2", 0.0, 1.7],
	&"finisher": [&"attack_3", 0.2, 1.7],
	&"karambit_1": [&"karambit_combo", 0.12, 1.6],
	&"karambit_2": [&"karambit_combo", 0.5, 1.6],
	&"karambit_3": [&"karambit_combo", 1.08, 1.5],
	&"karambit_4": [&"karambit_cross", 0.2, 1.4],
	&"scythe_1": [&"scythe_1", 0.15, 1.3],
	&"scythe_2": [&"scythe_2", 0.0, 1.2],
	&"scythe_3": [&"scythe_3", 0.15, 1.2],
}
## Tempo in m/s, bei dem der Sprint-Clip ohne Rutschen läuft.
const SPRINT_SPEED := 8.5
const JOG_SPEED := 4.0

@export var lean_side_degrees := 9.0
## Neigung weg von der Wand beim Wallrun.
@export var wall_lean_degrees := 7.0
## Der Clip streckt die Beine zur Wand und braucht mehr Abstand als die Kapsel.
@export var wall_offset := 0.45
@export var ghost_material: ShaderMaterial

var _player: Player
var _lean := 0.0
var _ghost_left := 0.0
var _shouldered := 0.0
var _last_velocity := Vector3.ZERO
## Solange die laufende Einzelbewegung (Absprung, Landung) Vorrang hat.
var _one_shot_left := 0.0

@onready var _hero: HeroModel = $Model/Hero
@onready var _model: Node3D = $Model
@onready var _dust: GPUParticles3D = $Dust
@onready var _trail: BladeTrail = $BladeTrail
@onready var _trail_left: BladeTrail = $BladeTrailLeft


func _ready() -> void:
	_player = owner
	_player.jumped.connect(_on_jumped)
	_player.landed.connect(_on_landed)
	_player.attack_started.connect(_on_attack_started)
	_player.weapon_changed.connect(_show_weapon)
	_player.slid.connect(_on_slid)
	_player.woke.connect(_on_woke)
	_show_weapon(_player.weapons[0])


func _physics_process(delta: float) -> void:
	_hero.player.speed_scale = 0.0 if _player.is_hit_stopped() else 1.0
	if _player.is_hit_stopped():
		return
	_one_shot_left -= delta
	_update_lean(delta)
	_update_animation()
	_trail.emitting = _player.state.name in [&"Attack", &"Dash"]
	_trail_left.emitting = _trail.emitting
	var rests := _player.weapon.shouldered and _player.state.name not in [&"Attack", &"Hurt"]
	_shouldered = move_toward(_shouldered, float(rests), delta / (SHOULDER_TIME if rests else UNSHOULDER_TIME))
	_hero.shoulder(smoothstep(0.0, 1.0, _shouldered))

	if _player.state.name == &"Dash":
		_ghost_left -= delta
		if _ghost_left <= 0.0:
			_ghost_left = GHOST_INTERVAL
			_hero.spawn_ghost(ghost_material, 1.0, GHOST_FADE)
	else:
		_ghost_left = 0.0


func _update_animation() -> void:
	match _player.state.name:
		&"Ground":
			var speed := _player.horizontal_speed()
			if speed > 6.0:
				_hero.play(&"sprint", 0.12, speed / SPRINT_SPEED)
			elif speed > 0.5:
				_hero.play(&"jog", 0.15, clampf(speed / JOG_SPEED, 0.5, 1.6))
			elif _one_shot_left <= 0.0:
				_hero.play(_player.weapon.idle_clip, 0.25)
		&"Air":
			if _one_shot_left <= 0.0:
				_hero.play(&"fall" if _player.velocity.y < -9.0 else &"air", 0.2)
		&"Dash":
			_hero.play(&"dash", 0.05, 1.4)
		&"WallRun":
			_hero.play(&"wall_run" if _player.wall_side > 0 else &"wall_run_left", 0.12, 1.05)
		&"Slide":
			if _one_shot_left <= 0.0:
				_hero.play(&"slide", 0.1)
		&"Hurt":
			_hero.play(&"hit" if _player.is_alive() else &"death", 0.06)
		&"LevelTurn":
			_hero.play(&"fall", 0.2)


func _update_lean(delta: float) -> void:
	var to_local := Basis(Vector3.UP, -_player.facing_yaw)
	var velocity := _player.horizontal_velocity()
	var acceleration := to_local * (velocity - _last_velocity) / delta
	_last_velocity = velocity
	var goal := clampf(-acceleration.x / 60.0, -1.0, 1.0) * deg_to_rad(lean_side_degrees)
	if _player.wall_side != 0:
		goal = _player.wall_side * deg_to_rad(wall_lean_degrees)
	_lean = lerpf(_lean, goal, 1.0 - exp(-10.0 * delta))
	_model.rotation.z = _lean
	_model.position.x = lerpf(
			_model.position.x, -_player.wall_side * wall_offset, 1.0 - exp(-14.0 * delta))


func _one_shot(animation: StringName, time: float, blend: float, speed: float) -> void:
	_one_shot_left = time
	_hero.restart(animation, blend, speed)


func _on_jumped(is_double: bool) -> void:
	if is_double:
		_one_shot(&"double_jump", 0.5, 0.06, 2.2)
		_dust.restart()
	else:
		_one_shot(&"jump", 0.2, 0.06, 1.4)


func _on_landed(fall_speed: float) -> void:
	if _player.state.name == &"Wake":
		return
	_one_shot_left = 0.0
	if fall_speed > 8.0:
		_dust.restart()
	if _player.horizontal_speed() < 0.5:
		_one_shot(&"land", 0.35, 0.05, 1.5)


func _on_slid() -> void:
	_one_shot(&"slide_start", 0.18, 0.05, 2.5)
	_dust.restart()


## Aufstehen ist die Sterbebewegung rückwärts.
func _on_woke(duration: float) -> void:
	_hero.player.stop(true)
	_hero.player.play(&"death", 0.0, -_hero.player.get_animation(&"death").length / duration, true)


func _show_weapon(weapon: WeaponData) -> void:
	_hero.show_weapon(weapon.model, weapon.pair)
	_trail.start_new(_hero.weapon, weapon.trail_base, weapon.trail_tip)
	_trail_left.start_new(_hero.off_hand, weapon.trail_base, weapon.trail_tip)
	if _player.weapon:  # nicht beim ersten Ausrüsten
		_hero.spawn_ghost(ghost_material, 1.0, GHOST_FADE)


func _on_attack_started(attack: AttackData) -> void:
	var clip: Array = ATTACKS[attack.animation]
	_one_shot_left = 0.0
	_hero.restart(clip[0], 0.05, clip[2], clip[1])
