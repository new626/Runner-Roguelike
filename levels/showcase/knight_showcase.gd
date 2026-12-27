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
	_build_cloister()
	_trail.blade = _knight.blade
	_trail.base_offset = Vector3(0, _knight.blade_length * 0.5, 0)
	_trail.tip_offset = Vector3(0, _knight.blade_length, 0)
	_trail.color = CRIMSON
	add_child(_trail)
	# Erst wenn die Knochen fertig sind, sonst hängt die Spur ein Bild hinter der Klinge.
	_trail.set_process(false)
	_knight.skeleton.skeleton_updated.connect(func() -> void: _trail._process(get_process_delta_time()))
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


#region Kreuzgang

func _stone(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 1.0
	material.metallic_specular = 0.0
	return material


func _box(size: Vector3, at: Transform3D, material: Material) -> void:
	var instance := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	box.material = material
	instance.mesh = box
	instance.transform = at
	add_child(instance)


## Spitzbogen aus zwei Kreisbögen zwischen zwei Pfeilern; `keep` < 1 lässt ihn abgebrochen enden.
func _arch(at: Transform3D, width: float, height: float, keep: float, material: Material) -> void:
	const PIECES := 9
	for side: float in [-1.0, 1.0]:
		_box(Vector3(0.7, height, 0.7), at * Transform3D(Basis(), Vector3(side * width / 2, height / 2, 0)), material)
		_box(Vector3(1.0, 0.3, 1.0), at * Transform3D(Basis(), Vector3(side * width / 2, height, 0)), material)
		_box(Vector3(1.0, 0.4, 1.0), at * Transform3D(Basis(), Vector3(side * width / 2, 0.2, 0)), material)
		var pieces := PIECES if side < 0.0 else int(PIECES * keep)
		for i in pieces:
			var angle := (i + 0.5) / PIECES * deg_to_rad(60.0)
			var point := Vector3(side * (cos(angle) * width - width / 2), height + 0.15 + sin(angle) * width, 0)
			_box(Vector3(0.45, width * 0.125, 0.55), at * Transform3D(Basis(Vector3.BACK, side * angle), point), material)


func _build_cloister() -> void:
	var tiles := [_stone(Color(0.20, 0.19, 0.25)), _stone(Color(0.17, 0.165, 0.22)), _stone(Color(0.23, 0.215, 0.27))]
	for x in range(-9, 10):
		for z in range(-10, 9):
			var tilt := Basis(Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized(), randf_range(0, 0.012))
			_box(Vector3(1.37, 0.3, 1.37), Transform3D(tilt, Vector3(x * 1.4, -0.15, z * 1.4)), tiles.pick_random())
	_box(Vector3(200, 0.2, 200), Transform3D(Basis(), Vector3(0, -0.32, 0)), _stone(Color(0.07, 0.06, 0.10)))
	var near := _stone(Color(0.17, 0.155, 0.225))
	var far := _stone(Color(0.24, 0.21, 0.33))
	for i in 12:
		var angle := TAU * i / 12.0
		var turn := Basis(Vector3.UP, angle)
		_arch(Transform3D(turn, turn * Vector3(0, 0, 12.5)), 4.6, 4.2, [1.0, 0.35, 1.0, 0.7][i % 4], near)
		_arch(Transform3D(turn, turn * Vector3(0, 0, 24)), 7.5, 8.5, 1.0, far)
	var moon := MeshInstance3D.new()
	var disc := SphereMesh.new()
	disc.radius = 11.0
	disc.height = 22.0
	var pale := StandardMaterial3D.new()
	pale.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pale.disable_fog = true
	pale.albedo_color = Color(0.80, 0.78, 0.92)
	disc.material = pale
	moon.mesh = disc
	moon.position = Vector3(-34, 42, 125)
	add_child(moon)
	for i in 9: # Türme im Dunst
		var angle := TAU * i / 9.0 + 0.2
		var height := randf_range(22, 40)
		var at := Vector3(sin(angle), 0, cos(angle)) * randf_range(48, 62)
		_box(Vector3(6, height, 6), Transform3D(Basis(Vector3.UP, angle), at + Vector3.UP * height / 2), far)
		var roof := MeshInstance3D.new()
		var cone := CylinderMesh.new()
		cone.top_radius = 0.0
		cone.bottom_radius = 5.0
		cone.height = 14.0
		cone.radial_segments = 6
		cone.material = far
		roof.mesh = cone
		roof.position = at + Vector3.UP * (height + 7.0)
		add_child(roof)

#endregion
