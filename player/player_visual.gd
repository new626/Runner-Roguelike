class_name PlayerVisual
extends Node3D
## Bewegungsgefühl ohne Animationen: Neigung, Stauchung, Salto, Dash-Spur.
## Wirkt nur auf den Knoten "Model". Für eine echte Figur dessen Inhalt
## ersetzen und motion_strength senken.

const GHOST_INTERVAL := 0.035
const GHOST_FADE := 0.22
const FLIP_TIME := 0.38

@export_range(0.0, 1.0) var motion_strength := 1.0
@export var lean_forward_degrees := 13.0
@export var lean_side_degrees := 16.0
@export var ghost_mesh: Mesh
@export var ghost_material: StandardMaterial3D

var _player: Player
var _squash := 0.0
var _squash_speed := 0.0
var _lean := Vector2.ZERO
var _stride := 0.0
var _flip_left := 0.0
var _ghost_left := 0.0
var _last_velocity := Vector3.ZERO

@onready var _model: Node3D = $Model
@onready var _dust: GPUParticles3D = $Dust


func _ready() -> void:
	_player = owner
	_player.jumped.connect(_on_jumped)
	_player.landed.connect(_on_landed)


func _physics_process(delta: float) -> void:
	var dashing := _player.state.name == &"Dash"
	_update_lean(dashing, delta)

	# Gedämpfte Feder: positiv = gestreckt, negativ = gestaucht.
	_squash_speed += (-_squash * 420.0 - _squash_speed * 24.0) * delta
	_squash += _squash_speed * delta
	var stretch := _squash + (0.12 if dashing else 0.0)
	var height := clampf(1.0 + stretch * motion_strength, 0.55, 1.4)

	var bob := 0.0
	if _player.is_on_floor():
		_stride += _player.horizontal_speed() * delta * 1.15
		bob = absf(sin(_stride)) * 0.12 * minf(_player.horizontal_speed() / 8.0, 1.0)

	_flip_left = maxf(_flip_left - delta, 0.0)
	var progress := 1.0 - _flip_left / FLIP_TIME
	var flip := -TAU * smoothstep(0.0, 1.0, progress) if _flip_left > 0.0 else 0.0

	var tilt := Basis.from_euler(Vector3(_lean.x + flip, 0.0, _lean.y) * motion_strength)
	var turned := tilt * Basis.from_scale(Vector3(1.0 / sqrt(height), height, 1.0 / sqrt(height)))
	# Beim Salto um die Körpermitte drehen, sonst um die Füße.
	var pivot := Vector3.UP * (0.9 if _flip_left > 0.0 else 0.0)
	_model.transform = Transform3D(
			turned, pivot - turned * pivot + Vector3.UP * bob * motion_strength)

	if dashing:
		_ghost_left -= delta
		if _ghost_left <= 0.0:
			_ghost_left = GHOST_INTERVAL
			_spawn_ghost()
	else:
		_ghost_left = 0.0


func _update_lean(dashing: bool, delta: float) -> void:
	var to_local := Basis(Vector3.UP, -_player.facing_yaw)
	var speed := to_local * _player.horizontal_velocity()
	var acceleration := to_local * (_player.horizontal_velocity() - _last_velocity) / delta
	_last_velocity = _player.horizontal_velocity()
	var goal := Vector2(
			clampf(speed.z / _player.stats.run_speed, -1.0, 1.0) * deg_to_rad(lean_forward_degrees),
			clampf(-acceleration.x / 60.0, -1.0, 1.0) * deg_to_rad(lean_side_degrees))
	if dashing:
		goal = Vector2(-deg_to_rad(32.0), 0.0)
	_lean = _lean.lerp(goal, 1.0 - exp(-14.0 * delta))


func _on_jumped(is_double: bool) -> void:
	_squash_speed = 5.0
	if is_double:
		_flip_left = FLIP_TIME
		_dust.restart()


func _on_landed(fall_speed: float) -> void:
	_flip_left = 0.0
	_squash_speed = -clampf(fall_speed * 0.45, 2.0, 10.0)
	if fall_speed > 8.0:
		_dust.restart()


func _spawn_ghost() -> void:
	var ghost := MeshInstance3D.new()
	var material: StandardMaterial3D = ghost_material.duplicate()
	ghost.mesh = ghost_mesh
	ghost.material_override = material
	ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_player.add_sibling(ghost)
	ghost.global_transform = _model.global_transform.translated_local(Vector3.UP * 0.9)
	ghost.reset_physics_interpolation()
	var tween := ghost.create_tween()
	tween.tween_property(material, "albedo_color:a", 0.0, GHOST_FADE)
	tween.tween_callback(ghost.queue_free)
