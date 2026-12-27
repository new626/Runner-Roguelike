class_name CameraRig
extends Node3D
## Verfolgerkamera: CameraRig (Position) > Pivot (Drehung) > SpringArm > Kamera.
## Die Kamera schaut entlang der Laufrichtung der Ebene, nicht der Figur.

@export var follow_rate := 25.0
@export var fall_follow_rate := 20.0
@export var focus_height := 1.7
## Dauer der weichen 180°-Drehung in Sekunden.
@export var turn_duration := 0.7
## Wie weit die Kamera mitten in der Drehung heranfährt. Ohne das verdeckt
## die Kante der oberen Ebene die fallende Figur.
@export_range(0.0, 0.8) var turn_zoom := 0.5
## Wie schnell die Kamera nach einem Hindernis wieder auf Abstand geht.
@export var recover_rate := 6.0
@export var base_fov := 70.0
## Zusätzliches Sichtfeld im Dash, für mehr Tempogefühl.
@export var dash_fov_boost := 10.0

## Neigung beim Wallrun. Aus, wenn der harte Schnitt gewählt ist (Übelkeit).
@export var wall_tilt_degrees := 5.0

var target: Player
var yaw := 0.0
## 0 bis PI während der Drehung. Daran hängt auch das Tempo der Figur.
var turn_angle := 0.0
var is_turning := false

var _turn_start := 0.0
var _tween: Tween
var _shake := 0.0

@onready var _pivot: Node3D = $Pivot
@onready var _arm: SpringArm3D = $Pivot/SpringArm3D
@onready var _camera: Camera3D = $Pivot/Camera3D


func _physics_process(delta: float) -> void:
	if not target:
		return
	var goal := target.global_position + Vector3.UP * focus_height
	var weight := 1.0 - exp(-follow_rate * delta)
	global_position.x = lerpf(global_position.x, goal.x, weight)
	global_position.z = lerpf(global_position.z, goal.z, weight)
	global_position.y = lerpf(global_position.y, goal.y, 1.0 - exp(-fall_follow_rate * delta))
	_pivot.rotation.y = yaw
	var tilt := 0.0 if GameSettings.hard_camera_cut else -target.wall_side * deg_to_rad(wall_tilt_degrees)
	_pivot.rotation.z = lerpf(_pivot.rotation.z, tilt, 1.0 - exp(-8.0 * delta))
	_place_camera(1.0 - exp(-recover_rate * delta))


func _process(delta: float) -> void:
	if target:
		var boost := dash_fov_boost if target.state.name == &"Dash" else 0.0
		_camera.fov = lerpf(_camera.fov, base_fov + boost, 1.0 - exp(-12.0 * delta))
	_shake = move_toward(_shake, 0.0, delta * 1.2)
	_camera.h_offset = randf_range(-1.0, 1.0) * _shake
	_camera.v_offset = randf_range(-1.0, 1.0) * _shake


## Dreht um 180°. Mit hard_cut springt die Ansicht ohne Schwenk (gegen Übelkeit).
func turn_around(hard_cut: bool) -> void:
	_turn_start = yaw
	if hard_cut:
		_set_turn_angle(PI)
		_pivot.rotation.y = yaw
		_place_camera(1.0)
		reset_physics_interpolation()
		return
	is_turning = true
	_tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_method(_set_turn_angle, 0.0, PI, turn_duration)
	_tween.tween_callback(func() -> void: is_turning = false)


func snap_to_target(new_yaw: float) -> void:
	if _tween:
		_tween.kill()
	is_turning = false
	yaw = new_yaw
	global_position = target.global_position + Vector3.UP * focus_height
	_pivot.rotation.y = yaw
	# Der Federarm kennt den neuen Ort erst im nächsten Tick, also voller Abstand.
	_camera.position = _arm.position + _arm.basis.z * _arm.spring_length
	_camera.rotation = _arm.rotation
	reset_physics_interpolation()


func shake(strength: float) -> void:
	_shake = maxf(_shake, strength)


func _set_turn_angle(angle: float) -> void:
	turn_angle = angle
	yaw = wrapf(_turn_start + angle, -PI, PI)


## Bei Hindernissen sofort heran, danach sanft zurück.
func _place_camera(recover_weight: float) -> void:
	var free_length := minf(
			_arm.get_hit_length(), _arm.spring_length * (1.0 - turn_zoom * sin(turn_angle)))
	var current := _camera.position.distance_to(_arm.position)
	var length := minf(free_length, lerpf(current, free_length, recover_weight))
	_camera.position = _arm.position + _arm.basis.z * length
	_camera.rotation = _arm.rotation
