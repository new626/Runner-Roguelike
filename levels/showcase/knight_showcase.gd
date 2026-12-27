extends Node3D
## Vorführung des runenverfluchten Ritters in einem verfallenen Kreuzgang, etwa 19 Sekunden.
## godot --path . --fixed-fps 30 --write-movie ritter.avi levels/showcase/knight_showcase.tscn

const CRIMSON := Color(0.55, 0.03, 0.09)

## Beginn, Bewegung, Überblendung, Lauftempo, Kamera von/nach (Versatz zur Figur), Blickhöhe, Sichtfeld, Einstieg
const SHOTS := [
	[0.0, "rise", 0.0, 0.0, Vector3(-1.3, 0.5, -2.7), Vector3(-0.8, 0.7, -3.0), 0.85, 46.0, 0.0],
	[4.6, "idle", 0.3, 0.0, Vector3(0.7, 1.75, -1.5), Vector3(0.1, 1.78, -1.25), 1.74, 38.0, 0.0],
	[6.8, "walk", 0.2, 1.1, Vector3(0.9, 0.3, -3.6), Vector3(0.6, 0.4, -2.7), 1.15, 48.0, 0.0],
	[8.8, "attack_combo", 0.2, 0.0, Vector3(-2.0, 1.0, -2.2), Vector3(-1.2, 0.8, -2.8), 1.05, 50.0, 0.0],
	[12.3, "slam", 0.2, 0.0, Vector3(1.9, 0.5, -2.5), Vector3(1.6, 0.6, -2.5), 1.15, 52.0, 0.0],
	[14.2, "idle", 0.35, 0.0, Vector3(0.0, 1.15, -3.3), Vector3(0.0, 1.15, -3.3), 1.10, 42.0, 0.0],
]
const LENGTH := 19.5
const SLAM_HIT := 13.3

var _time := 0.0
var _shot := -1
var _shake := 0.0
var _slammed := false
var _trail := BladeTrail.new()

@onready var _knight: EnemyModel = $Knight
@onready var _camera: Camera3D = $Camera3D


func _ready() -> void:
	seed(5)
	_trail.color = CRIMSON
	add_child(_trail)
	_trail.follow(_knight)
	_process(0.0) # Kamera schon im ersten Bild richtig


func _process(delta: float) -> void:
	_time += delta
	if _time > LENGTH:
		if OS.has_feature("movie"):
			get_tree().quit()
		else:
			get_tree().reload_current_scene()
		return
	while _shot + 1 < SHOTS.size() and _time >= SHOTS[_shot + 1][0]:
		_shot += 1
		_knight.restart(SHOTS[_shot][1], SHOTS[_shot][2])
	var shot: Array = SHOTS[_shot]
	_knight.position.z -= shot[3] * delta
	_trail.emitting = shot[1] in ["attack_combo", "slam"]
	if not _slammed and _time >= SLAM_HIT:
		_slammed = true
		_shake = 0.35
	_shake = move_toward(_shake, 0.0, delta * 0.9)
	var end: float = SHOTS[_shot + 1][0] if _shot + 1 < SHOTS.size() else LENGTH
	var k := smoothstep(shot[0], end, _time)
	var offset := (shot[4] as Vector3).lerp(shot[5], k)
	if _shot == SHOTS.size() - 1: # zum Schluss einmal herum
		offset = offset.rotated(Vector3.UP, lerpf(-0.5, TAU - 0.5, k))
	var anchor := Vector3(0, 0, _knight.position.z)
	_camera.fov = shot[7]
	_camera.position = anchor + offset
	_camera.look_at(anchor + Vector3(0, shot[6], 0))
	_camera.h_offset = randf_range(-1.0, 1.0) * _shake * 0.2
	_camera.v_offset = randf_range(-1.0, 1.0) * _shake * 0.2
