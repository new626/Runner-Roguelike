class_name CameraRig
extends Node3D
## Verfolgerkamera: CameraRig (Position) > Pivot (Drehung) > SpringArm > Kamera.
## Die Kamera schaut entlang der Laufrichtung der Ebene, nicht der Figur.

@export var follow_rate := 25.0
@export var fall_follow_rate := 20.0
@export var focus_height := 1.7
## Dauer der weichen Drehung um 180° in Sekunden. Um 90° geht es schneller.
@export var turn_duration := 0.7
@export var quarter_turn_duration := 0.5
## Wie weit die Kamera mitten in der Drehung heranfährt. Ohne das verdeckt
## die Kante der oberen Ebene die fallende Figur.
@export_range(0.0, 0.8) var turn_zoom := 0.5
## Wie schnell die Kamera nach einem Hindernis wieder auf Abstand geht.
@export var recover_rate := 6.0
@export var base_fov := 70.0
## Zusätzliches Sichtfeld im Dash, für mehr Tempogefühl.
@export var dash_fov_boost := 10.0
## Dasselbe bei vollem Schwung.
@export var momentum_fov_boost := 6.0

## Neigung beim Wallrun. Aus, wenn der harte Schnitt gewählt ist (Übelkeit).
@export var wall_tilt_degrees := 5.0

@export_group("Kampf")
## Im Kampf bleibt der Gegner um so viel Grad neben der Mitte: weniger, und die Figur verdeckt ihn.
@export var fight_min_degrees := 28.0
@export var fight_max_degrees := 45.0
@export var fight_turn_degrees := 110.0
@export var fight_distance := 16.0
## Anteil des normalen Abstands, auf den die Kamera im Kampf heranfährt.
@export_range(0.3, 1.0) var fight_zoom := 0.55

## Kamera beim Rutschen: schnell hinunter, langsam wieder hoch.
@export var low_focus_height := 0.75
@export var low_pitch_degrees := -2.0
@export var low_rate := 16.0
@export var rise_rate := 3.0

var target: Player
var yaw := 0.0
## Ganzer Drehwinkel und Fortschritt (0 bis 1). Daran hängt auch das Tempo der Figur.
var turn_angle := 0.0
var turn_progress := 0.0
var is_turning := false

## Blick entlang der Strecke. Dorthin kehrt die Kamera nach einem Kampf zurück.
var _run_yaw := 0.0
var _turn_start := 0.0
var _turn_sweep := 0.0
var _turn_zoom := 0.0
var _tween: Tween
var _shake := 0.0
var _low := 0.0
var _zoom := 1.0

@onready var _pivot: Node3D = $Pivot
@onready var _arm: SpringArm3D = $Pivot/SpringArm3D
@onready var _camera: Camera3D = $Pivot/Camera3D
@onready var _arm_pitch := _arm.rotation.x


func _physics_process(delta: float) -> void:
	if not target:
		return
	# Beim Rutschen flach hinterher, damit auch die Kamera unter der Kante durchpasst.
	var rate := low_rate if target.is_low else rise_rate
	_low = lerpf(_low, float(target.is_low), 1.0 - exp(-rate * delta))
	_arm.rotation.x = lerpf(_arm_pitch, deg_to_rad(low_pitch_degrees), _low)
	var goal := target.global_position + Vector3.UP * lerpf(focus_height, low_focus_height, _low)
	var weight := 1.0 - exp(-follow_rate * delta)
	global_position.x = lerpf(global_position.x, goal.x, weight)
	global_position.z = lerpf(global_position.z, goal.z, weight)
	global_position.y = lerpf(global_position.y, goal.y, 1.0 - exp(-fall_follow_rate * delta))
	if not is_turning:
		_follow_fight(delta)
	_pivot.rotation.y = yaw
	var tilt := 0.0 if GameSettings.hard_camera_cut else -target.wall_side * deg_to_rad(wall_tilt_degrees)
	_pivot.rotation.z = lerpf(_pivot.rotation.z, tilt, 1.0 - exp(-8.0 * delta))
	_place_camera(1.0 - exp(-recover_rate * delta))


func _process(delta: float) -> void:
	if target:
		var boost := dash_fov_boost if target.state.name == &"Dash" else 0.0
		boost += momentum_fov_boost * target.momentum.amount / target.stats.momentum_max
		_camera.fov = lerpf(_camera.fov, base_fov + boost, 1.0 - exp(-12.0 * delta))
	_shake = move_toward(_shake, 0.0, delta * 1.2)
	_camera.h_offset = randf_range(-1.0, 1.0) * _shake
	_camera.v_offset = randf_range(-1.0, 1.0) * _shake


## Hält den nächsten kämpfenden Gegner (Gruppe "fighting") schräg neben der Figur im Bild.
func _follow_fight(delta: float) -> void:
	var step := angle_difference(yaw, _run_yaw)
	var zoom := 1.0
	var nearest := fight_distance
	for enemy: Node3D in get_tree().get_nodes_in_group(&"fighting"):
		var offset := enemy.global_position - target.global_position
		offset.y = 0.0
		if offset.length() < nearest:
			nearest = offset.length()
			zoom = fight_zoom
			var away := angle_difference(yaw, atan2(-offset.x, -offset.z))
			var side := -1.0 if away < 0.0 else 1.0
			# Ganz nah springt die Richtung zu stark, dann bleibt der Blick stehen, außer er verdeckt die Figur.
			step = 0.0 if nearest < 1.2 and absf(away) < PI * 0.5 else away - side * clampf(
					absf(away), deg_to_rad(fight_min_degrees), deg_to_rad(fight_max_degrees))
	_zoom = lerpf(_zoom, zoom, 1.0 - exp(-3.0 * delta))
	var limit := deg_to_rad(fight_turn_degrees) * delta
	yaw = wrapf(yaw + clampf(step * (1.0 - exp(-4.0 * delta)), -limit, limit), -PI, PI)


## Dreht um den Winkel, positiv nach links. Mit hard_cut springt die Ansicht ohne Schwenk (gegen Übelkeit).
func turn(angle: float, hard_cut: bool) -> void:
	turn_angle = angle
	_turn_start = yaw
	# Ein Kampf kann den Blick verschoben haben. Das Ziel zählt ab der Laufrichtung.
	_turn_sweep = angle + angle_difference(yaw, _run_yaw)
	var quarter := absf(angle) < 2.0
	_turn_zoom = 0.0 if hard_cut else turn_zoom
	if hard_cut:
		_cut()
		if not quarter:
			return
	is_turning = true
	_tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if hard_cut:
		# Nur der Blick springt. Die Figur fliegt dieselbe Kurve wie sonst, sonst verfehlt sie den Ausgang.
		_tween.tween_property(self, "turn_progress", 1.0, quarter_turn_duration).from(0.0)
	else:
		_tween.tween_method(_set_turn_progress, 0.0, 1.0, quarter_turn_duration if quarter else turn_duration)
	_tween.tween_callback(func() -> void: is_turning = false)


func _cut() -> void:
	_set_turn_progress(1.0)
	_pivot.rotation.y = yaw
	_place_camera(1.0)
	reset_physics_interpolation()


func snap_to_target(new_yaw: float) -> void:
	if _tween:
		_tween.kill()
	is_turning = false
	_zoom = 1.0
	_low = 0.0
	_arm.rotation.x = _arm_pitch
	yaw = new_yaw
	_run_yaw = new_yaw
	global_position = target.global_position + Vector3.UP * focus_height
	_pivot.rotation.y = yaw
	# Der Federarm kennt den neuen Ort erst im nächsten Tick, also voller Abstand.
	_camera.position = _arm.position + _arm.basis.z * _arm.spring_length
	_camera.rotation = _arm.rotation
	reset_physics_interpolation()


func shake(strength: float) -> void:
	_shake = maxf(_shake, strength)


func _set_turn_progress(progress: float) -> void:
	turn_progress = progress
	yaw = wrapf(_turn_start + _turn_sweep * progress, -PI, PI)
	if progress == 1.0:
		_run_yaw = yaw


## Bei Hindernissen sofort heran, danach sanft zurück.
func _place_camera(recover_weight: float) -> void:
	var free_length := minf(
			_arm.get_hit_length(), _arm.spring_length * _zoom * (1.0 - _turn_zoom * sin(turn_progress * PI)))
	var current := _camera.position.distance_to(_arm.position)
	var length := minf(free_length, lerpf(current, free_length, recover_weight))
	_camera.position = _arm.position + _arm.basis.z * length
	_camera.rotation = _arm.rotation
