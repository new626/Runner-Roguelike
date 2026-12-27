extends Node3D
## Kurze Vorführung von Gegner und Boss auf einem Neon-Dach, etwa 20 Sekunden.
## Ansehen: Szene öffnen und F6. Als Video:
## godot --path . --fixed-fps 30 --write-movie gegner.avi levels/showcase/enemy_showcase.tscn

const PINK := Color(1.0, 0.15, 0.45)
const ORANGE := Color(1.0, 0.4, 0.08)
const CYAN := Color(0.1, 0.8, 1.0)

## Beginn, Figur, Bewegung, Clip-Tempo, Lauftempo, Kamera von/nach (Versatz zur Figur), Blickhöhe, Sichtfeld
const SHOTS := [
	[0.0, "Ronin", "idle", 1.0, 0.0, Vector3(1.3, 1.45, -1.5), Vector3(0.35, 1.55, -1.35), 1.5, 36.0],
	[2.0, "Ronin", "run", 1.25, 6.2, Vector3(-1.7, 0.6, -2.6), Vector3(-2.5, 0.8, -0.8), 1.0, 46.0],
	[4.2, "Ronin", "attack_combo", 1.1, 0.0, Vector3(-2.2, 1.1, -2.3), Vector3(-1.1, 0.9, -2.9), 0.95, 46.0],
	[6.8, "Ronin", "jump_attack", 1.15, 0.0, Vector3(2.2, 0.5, -2.4), Vector3(1.7, 0.6, -2.5), 1.05, 48.0],
	[8.8, "Shogun", "walk", 1.0, 1.9, Vector3(0.9, 0.35, -7.5), Vector3(0.7, 0.5, -4.6), 1.9, 46.0],
	[11.8, "Shogun", "idle", 1.0, 0.0, Vector3(0.9, 2.75, -2.6), Vector3(0.1, 2.75, -2.2), 2.75, 40.0],
	[13.6, "Shogun", "slam", 1.0, 0.0, Vector3(-3.6, 0.7, -4.6), Vector3(-3.2, 0.9, -4.4), 1.75, 54.0],
	[15.7, "Shogun", "sweep", 1.0, 0.0, Vector3(3.0, 1.2, -4.8), Vector3(2.0, 1.4, -5.0), 1.75, 50.0],
	[17.6, "Alle", "idle", 1.0, 0.0, Vector3(1.6, 0.9, -6.8), Vector3(-0.4, 1.1, -5.6), 1.7, 46.0],
]
const LENGTH := 21.0
const SLAM_HIT := 14.8

var _time := 0.0
var _shot := -1
var _shake := 0.0
var _slammed := false
var _trails := {}

@onready var _ronin: EnemyModel = $Ronin
@onready var _shogun: EnemyModel = $Shogun
@onready var _hero: HeroModel = $Hero
@onready var _camera: Camera3D = $Camera3D


func _ready() -> void:
	seed(11)
	_build_city()
	for model: EnemyModel in [_ronin, _shogun]:
		var trail := BladeTrail.new()
		trail.blade = model.blade
		trail.base_offset = Vector3(0, model.blade_length * 0.55, 0)
		trail.tip_offset = Vector3(0, model.blade_length, 0)
		trail.color = (ORANGE if model == _shogun else PINK) * Color(0.45, 0.45, 0.45)
		add_child(trail)
		# Erst wenn die Knochen fertig sind, sonst hängt die Spur ein Bild hinter der Klinge.
		trail.set_process(false)
		model.skeleton.skeleton_updated.connect(func() -> void: trail._process(get_process_delta_time()))
		_trails[model] = trail
	_hero.play(&"idle", 0.0)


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
		_begin()
	var shot: Array = SHOTS[_shot]
	var actor := _actor()
	actor.position.z -= shot[4] * delta
	for model: EnemyModel in _trails:
		_trails[model].emitting = model == actor and shot[2] in ["attack_combo", "jump_attack", "slam", "sweep"]
	if not _slammed and _time >= SLAM_HIT:
		_slammed = true
		_shake = 0.5
		_shockwave(_shogun.position + Vector3(0, 0.08, -3.0))
	_place_camera(delta)


func _actor() -> EnemyModel:
	return _ronin if SHOTS[_shot][1] == "Ronin" else _shogun


func _begin() -> void:
	var shot: Array = SHOTS[_shot]
	var all: bool = shot[1] == "Alle"
	_ronin.visible = shot[1] == "Ronin" or all
	_shogun.visible = shot[1] == "Shogun" or all
	_hero.visible = all
	if all: # Größenvergleich
		_ronin.position = _shogun.position + Vector3(2.0, 0, -0.9)
		_hero.position = _shogun.position + Vector3(-2.0, 0, -0.9)
		_ronin.restart(&"idle", 0.0)
	_actor().restart(shot[2], 0.0 if _shot in [0, 4, 8] else 0.18, shot[3])


func _place_camera(delta: float) -> void:
	_shake = move_toward(_shake, 0.0, delta * 0.9)
	var shot: Array = SHOTS[_shot]
	var end: float = SHOTS[_shot + 1][0] if _shot + 1 < SHOTS.size() else LENGTH
	var k := smoothstep(shot[0], end, _time)
	var anchor := Vector3(0, 0, _actor().position.z)
	_camera.fov = shot[8]
	_camera.position = anchor + (shot[5] as Vector3).lerp(shot[6], k)
	_camera.look_at(anchor + Vector3(0, shot[7], 0))
	_camera.h_offset = randf_range(-1.0, 1.0) * _shake * 0.3
	_camera.v_offset = randf_range(-1.0, 1.0) * _shake * 0.3


func _shockwave(at: Vector3) -> void:
	for k in 2:
		var ring := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = 0.90
		torus.outer_radius = 1.0
		torus.material = _glow(ORANGE, 3.0)
		ring.mesh = torus
		ring.position = at
		ring.scale = Vector3.ONE * 0.1
		add_child(ring)
		var tween := ring.create_tween().set_parallel()
		tween.tween_property(ring, "scale", Vector3(1, 0.3, 1) * (2.6 + 2.2 * k), 0.4 + 0.15 * k).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		tween.tween_property(torus.material, "albedo_color:a", 0.0, 0.45 + 0.15 * k)
		tween.chain().tween_callback(ring.queue_free)
	var sparks := CPUParticles3D.new()
	sparks.one_shot = true
	sparks.explosiveness = 1.0
	sparks.amount = 70
	sparks.lifetime = 0.8
	sparks.direction = Vector3.UP
	sparks.spread = 70.0
	sparks.initial_velocity_min = 3.0
	sparks.initial_velocity_max = 11.0
	sparks.gravity = Vector3(0, -14, 0)
	sparks.particle_flag_align_y = true
	var shape := BoxMesh.new()
	shape.size = Vector3(0.03, 0.26, 0.03)
	shape.material = _glow(ORANGE.lerp(Color.WHITE, 0.25), 3.0)
	sparks.mesh = shape
	sparks.position = at
	add_child(sparks)
	sparks.emitting = true


#region Stadt

func _glow(color: Color, energy: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = Color(color.r * energy, color.g * energy, color.b * energy)
	return material


func _box(size: Vector3, at: Vector3, material: Material) -> void:
	var instance := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	box.material = material
	instance.mesh = box
	instance.position = at
	add_child(instance)


func _build_city() -> void:
	var roof := ShaderMaterial.new()
	roof.shader = preload("res://shaders/neon_roof.gdshader")
	roof.set_shader_parameter("line_color", PINK)
	_box(Vector3(18, 24, 70), Vector3(0, -12, -8), roof)
	var building := ShaderMaterial.new()
	building.shader = preload("res://shaders/neon_building.gdshader")
	for i in 96:
		var angle := TAU * i / 96.0 + randf_range(-0.03, 0.03)
		var row := i % 3
		var size := Vector3(randf_range(7, 13), randf_range(44, 62) + row * 10.0, randf_range(7, 13))
		var at := Vector3(cos(angle) * (50.0 + row * 18.0), -46.0 + size.y * 0.5 + randf_range(-4, 8), -8 + sin(angle) * (66.0 + row * 18.0))
		_box(size, at, building)
		if row == 0 and i % 2:
			_box(Vector3(0.25, randf_range(5, 11), 1.7), at + Vector3(-signf(at.x) * (size.x * 0.5 + 0.2), 22.0 - size.y * 0.1, 0), _glow([CYAN, PINK, ORANGE].pick_random(), 1.5))

#endregion
