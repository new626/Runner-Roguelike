extends Node3D
## Kurze Vorführung der Figur auf Neon-Dächern, etwa 21 Sekunden.
## Ansehen: Szene öffnen und F6. Als Video:
## godot --path . --fixed-fps 60 --write-movie showcase.avi levels/showcase/hero_showcase.tscn

const GRAVITY := 24.0
const CYAN := Color(0.1, 0.8, 1.0)
const PINK := Color(1.0, 0.15, 0.45)
const ORANGE := Color(1.0, 0.45, 0.1)

## Zeit, Name, Tempo vorwärts, Absprungtempo (0 = keins), Bewegung, Überblendung, Clip-Tempo, Einstieg
const STEPS := [
	[0.0, "idle", 0.0, 0.0, "idle", 0.0, 1.0, 0.0],
	[2.6, "run", 7.0, 0.0, "jog", 0.25, 1.6, 0.0],
	[2.95, "sprint", 10.5, 0.0, "sprint", 0.2, 1.25, 0.0],
	[5.60, "jump", 10.5, 8.6, "jump", 0.08, 1.4, 0.0],
	[5.80, "air", 10.5, 0.0, "air", 0.15, 1.0, 0.0],
	[6.05, "flip", 10.5, 8.8, "double_jump", 0.08, 1.75, 0.0],
	[6.72, "fall", 10.5, 0.0, "air", 0.15, 1.0, 0.0],
	[7.02, "sprint", 10.5, 0.0, "sprint", 0.10, 1.25, 0.0],
	[8.70, "leap", 11.0, 6.0, "jump", 0.08, 1.4, 0.0],
	[8.98, "wall", 12.0, 0.0, "wall_run", 0.12, 1.15, 0.0],
	[10.55, "leave", 11.0, 7.0, "air", 0.12, 1.0, 0.0],
	[11.28, "sprint", 10.5, 0.0, "sprint", 0.10, 1.25, 0.0],
	[12.00, "slide", 11.0, 0.0, "slide", 0.16, 1.0, 0.0],
	[12.95, "sprint", 10.5, 0.0, "sprint", 0.18, 1.25, 0.0],
	[13.60, "dash", 26.0, 0.0, "dash", 0.05, 1.3, 0.0],
	[13.90, "combo", 1.6, 0.0, "combo", 0.08, 1.25, 0.0],
	[15.62, "end", 0.0, 0.0, "", 0.0, 1.25, 0.0],
	[16.55, "pose", 0.0, 0.0, "idle", 0.45, 1.0, 0.0],
]
const LENGTH := 20.5
## Abstand der Figur zur Wand: so berühren die Füße sie gerade.
const WALL_X := 2.2
const WALL_FACE := 3.05
## Zeitpunkte, zu denen die Kombo trifft, und welche Drohne es erwischt.
const HITS := [[14.16, 0], [14.54, 1], [15.21, 2]]

var _time := 0.0
var _step := -1
var _velocity_y := 0.0
var _z := 0.0
var _hit_stop := 0.0
var _shake := 0.0
var _ghost_left := 0.0
var _hits_done := 0
var _drones: Array[Node3D] = []
var _camera_position := Vector3.ZERO
var _camera_target := Vector3.ZERO
var _shot := ""

@onready var _hero: HeroModel = $Hero
@onready var _trail: BladeTrail = $BladeTrail
@onready var _camera: Camera3D = $Camera3D


func _ready() -> void:
	seed(7)
	_trail.blade = _hero.katana
	_trail.color = Color(1.0, 0.22, 0.1)
	_build_city()
	_hero.play(&"idle", 0.0)


func _process(delta: float) -> void:
	_shake = move_toward(_shake, 0.0, delta * 1.1)
	if _hit_stop > 0.0:
		_hit_stop -= delta
		_hero.player.speed_scale = 0.03
		_place_camera(delta)
		return
	_hero.player.speed_scale = 1.0
	_time += delta
	if _time > LENGTH:
		if OS.has_feature("movie"):
			get_tree().quit()
		else:
			get_tree().reload_current_scene()
		return
	while _step + 1 < STEPS.size() and _time >= STEPS[_step + 1][0]:
		_step += 1
		var step: Array = STEPS[_step]
		if step[3] > 0.0:
			_velocity_y = step[3]
		if step[4] != "":
			_hero.restart(step[4], step[5], step[6], step[7])
	_move(delta)
	_effects(delta)
	_place_camera(delta)


func _state() -> String:
	return STEPS[_step][1]


func _move(delta: float) -> void:
	var state := _state()
	var hero := _hero.position
	_z -= STEPS[_step][2] * delta
	hero.z = _z
	if state == "wall":
		var t := (_time - 8.98) / 1.57
		hero.y = lerpf(hero.y, 1.25 + sin(t * PI) * 0.55, 1.0 - exp(-9.0 * delta))
		_velocity_y = 0.0
	else:
		_velocity_y -= GRAVITY * delta
		hero.y += _velocity_y * delta
		if hero.y <= 0.0:
			hero.y = 0.0
			_velocity_y = 0.0
	var side := WALL_X if state in ["leap", "wall"] else 0.0
	hero.x = lerpf(hero.x, side, 1.0 - exp(-(9.0 if side > 0.0 else 4.5) * delta))
	_hero.position = hero
	var roll := 0.12 if state == "wall" else 0.0
	_hero.rotation.z = lerpf(_hero.rotation.z, roll, 1.0 - exp(-10.0 * delta))


func _effects(delta: float) -> void:
	var state := _state()
	_trail.emitting = state in ["flip", "dash", "combo"]
	if state in ["dash", "flip"]:
		_ghost_left -= delta
		if _ghost_left <= 0.0:
			_ghost_left = 0.05 if state == "dash" else 0.11
			_ghost()
	_hero.expression("mouth_angry", 1.0 if state in ["dash", "combo"] else 0.0)
	if _hits_done < HITS.size() and _time >= HITS[_hits_done][0]:
		var last := _hits_done == HITS.size() - 1
		_burst(_drones[HITS[_hits_done][1]].global_position, last)
		_drones[HITS[_hits_done][1]].queue_free()
		_hits_done += 1
		_hit_stop = 0.12 if last else 0.07
		_shake = 0.30 if last else 0.16
	for i in range(_hits_done, _drones.size()):
		_drones[i].rotation.y += delta * 1.5
		_drones[i].position.y = 1.25 + sin(_time * 2.4 + i * 2.0) * 0.08


func _ghost() -> void:
	var material := ShaderMaterial.new()
	material.shader = preload("res://shaders/ghost.gdshader")
	material.set_shader_parameter("color", Color(1.0, 0.16, 0.08))
	material.set_shader_parameter("strength", 0.8)
	for ghost in _hero.make_ghosts(material):
		add_child(ghost)
		ghost.global_transform = _hero.skeleton.global_transform
		var tween := ghost.create_tween()
		tween.tween_property(material, "shader_parameter/strength", 0.0, 0.32)
		tween.tween_callback(ghost.queue_free)


func _burst(at: Vector3, big: bool) -> void:
	for layer in 2:
		var sparks := CPUParticles3D.new()
		sparks.one_shot = true
		sparks.explosiveness = 1.0
		sparks.amount = (46 if big else 28) if layer == 0 else 14
		sparks.lifetime = 0.55 if layer == 0 else 0.8
		sparks.direction = Vector3(0, 0.35, -1)
		sparks.spread = 75.0
		sparks.initial_velocity_min = 3.0
		sparks.initial_velocity_max = 13.0 if layer == 0 else 6.0
		sparks.gravity = Vector3(0, -12, 0)
		sparks.scale_amount_min = 0.5
		sparks.scale_amount_max = 1.4
		var fade := Curve.new()
		fade.add_point(Vector2(0, 1))
		fade.add_point(Vector2(1, 0))
		sparks.scale_amount_curve = fade
		var shape := BoxMesh.new()
		shape.size = Vector3(0.025, 0.22, 0.025) if layer == 0 else Vector3(0.13, 0.09, 0.05)
		shape.material = _glow(ORANGE.lerp(Color.WHITE, 0.3), 3.0) if layer == 0 else _flat(Color(0.06, 0.05, 0.12))
		sparks.mesh = shape
		sparks.particle_flag_align_y = layer == 0
		sparks.position = at
		add_child(sparks)
		sparks.emitting = true
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.88
	torus.outer_radius = 1.0
	torus.material = _glow(CYAN, 2.5)
	ring.mesh = torus
	ring.position = at
	ring.rotation = Vector3(randf_range(0.6, 1.4), 0, randf_range(-0.7, 0.7))
	ring.scale = Vector3.ONE * 0.1
	add_child(ring)
	var tween := ring.create_tween().set_parallel()
	tween.tween_property(ring, "scale", Vector3(1, 0.05, 1) * (2.6 if big else 1.5), 0.22).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tween.tween_property(torus.material, "albedo_color:a", 0.0, 0.24)
	tween.chain().tween_callback(ring.queue_free)


#region Kamera

## Einstellung -> [Versatz zur Figur, Blickpunkt über der Figur, Sichtfeld, Nachführung]
func _view() -> Array:
	var t := _time
	if t < 1.5:
		var k := smoothstep(0.0, 1.5, t)
		return ["gesicht", Vector3(0.75 - 0.3 * k, 1.50, -1.25 - 0.15 * k), Vector3(0.05, 1.47, 0), 34.0, 0.0]
	if t < 2.75:
		var k := (t - 1.5) / 1.25
		return ["totale", Vector3(-2.1 + 0.5 * k, 0.45, -3.4), Vector3(0, 0.98, 0), 42.0, 0.0]
	if t < 5.35:
		var k := smoothstep(2.75, 4.6, t)
		return ["verfolger", Vector3(1.0 - 0.7 * k, 1.35 + 0.2 * k, 2.5 + 0.7 * k), Vector3(0, 1.05, -2.0), 58.0, 14.0]
	if t < 7.35:
		return ["sprung", Vector3(-3.9, 0.7, -2.2), Vector3(0, 1.25, -0.2), 52.0, 0.0]
	if t < 10.75:
		return ["wand", Vector3(-2.1, 1.3, 1.9), Vector3(0.75, 1.0, -0.9), 58.0, 11.0]
	if t < 11.75:
		return ["landung", Vector3(1.5, 0.6, -3.9), Vector3(0, 1.05, 0), 48.0, 0.0]
	if t < 13.3:
		return ["slide", Vector3(-2.7, 0.55, -1.5), Vector3(0, 0.6, 0.1), 50.0, 0.0]
	if t < 13.92:
		return ["dash", Vector3(0.7, 1.45, 3.1), Vector3(0, 1.0, -3.0), 70.0, 11.0]
	if t < 16.4:
		var k := smoothstep(13.92, 16.4, t)
		return ["kampf", Vector3(-3.0 + 0.5 * k, 0.95, -1.8 - 0.9 * k), Vector3(0.0, 0.95, -0.7 + 0.55 * k), 50.0, 5.0]
	var k := smoothstep(16.4, 19.7, t)
	var angle := lerpf(0.75, -0.50, k)
	var distance := lerpf(3.7, 1.45, k)
	return ["ende", Vector3(-sin(angle) * distance, lerpf(0.95, 1.46, k), -cos(angle) * distance),
			Vector3(0, lerpf(0.95, 1.42, k), 0), lerpf(50.0, 36.0, k), 9.0 if t < 16.9 else 0.0]


func _place_camera(delta: float) -> void:
	var view := _view()
	# Die Kamera folgt der Höhe nur gedämpft, sonst wirken Sprünge flach.
	var anchor := Vector3(_hero.position.x * 0.6, _hero.position.y * 0.55, _hero.position.z)
	var position_goal: Vector3 = anchor + view[1]
	var target_goal: Vector3 = anchor + view[2]
	var rate: float = view[4]
	if rate == 0.0 or (view[0] != _shot and view[0] != "ende"):
		_camera_position = position_goal
		_camera_target = target_goal
	else:
		var weight := 1.0 - exp(-rate * delta)
		_camera_position = _camera_position.lerp(position_goal, weight)
		_camera_target = _camera_target.lerp(target_goal, weight)
	_shot = view[0]
	_camera.fov = view[3]
	_camera.position = _camera_position
	_camera.look_at(_camera_target)
	_camera.h_offset = randf_range(-1.0, 1.0) * _shake * 0.35
	_camera.v_offset = randf_range(-1.0, 1.0) * _shake * 0.35

#endregion

#region Stadt

func _glow(color: Color, energy: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = Color(color.r * energy, color.g * energy, color.b * energy)
	return material


func _flat(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.8
	return material


func _box(size: Vector3, at: Vector3, material: Material, parent: Node3D = self) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	box.material = material
	instance.mesh = box
	instance.position = at
	parent.add_child(instance)
	return instance


func _roof(from: float, to: float, color: Color) -> void:
	var material := ShaderMaterial.new()
	material.shader = preload("res://shaders/neon_roof.gdshader")
	material.set_shader_parameter("line_color", color)
	_box(Vector3(8, 24, from - to), Vector3(0, -12, (from + to) * 0.5), material)


func _build_city() -> void:
	# Strecke: Dach, Lücke, Dach, Wandlauf über dem Abgrund, Dach mit Arena.
	_roof(9.0, -34.0, CYAN)
	_roof(-42.5, -66.0, PINK)
	_roof(-86.0, -150.0, CYAN)
	var building := ShaderMaterial.new()
	building.shader = preload("res://shaders/neon_building.gdshader")
	var wall := _flat(Color(0.20, 0.18, 0.36))
	wall.emission_enabled = true  # sonst verschwindet die dunkle Hose vor der Schattenseite
	wall.emission = Color(0.17, 0.10, 0.33)
	_box(Vector3(6, 44, 21), Vector3(WALL_FACE + 3.02, -8, -76.5), wall)
	for k in 3:
		_box(Vector3(0.05, 0.10, 20.6), Vector3(WALL_FACE, 0.35 + k * 2.1, -76.5), _glow([CYAN, PINK, CYAN][k], 1.8))
	for k in 6:
		_box(Vector3(0.04, 1.5, 0.9), Vector3(WALL_FACE, 3.6, -68.5 - k * 3.2), _glow(PINK if k % 2 else CYAN, 0.8))
	for i in 150:
		var side := -1.0 if i % 2 else 1.0
		var row := randi_range(0, 3)
		var size := Vector3(randf_range(7, 13), randf_range(40, 62) + row * 9.0, randf_range(7, 13))
		var at := Vector3(side * (13.0 + row * 13.0 + randf_range(0, 5)), -46.0 + size.y * 0.5 + randf_range(-6, 8), 30.0 - i * 1.7)
		_box(size, at, building)
		if row < 2 and randf() < 0.55:
			var color: Color = [CYAN, PINK, ORANGE].pick_random()
			var height := randf_range(5, 11)
			_box(Vector3(0.25, height, 1.7), Vector3(at.x - side * (size.x * 0.5 + 0.2), randf_range(0, 9), at.z + randf_range(-2, 2)), _glow(color, 1.5))
	for x: float in [-28, -10, 9, 26]:  # Abschluss am Horizont
		_box(Vector3(15, 80, 10), Vector3(x, -14 + absf(x) * 0.3, -190), building)
	# Dachaufbauten
	for z: float in [-9, -20, -61, -112, -139]:
		_box(Vector3(1.3, 1.1, 1.8), Vector3(3.0 * (1 if int(z) % 4 else -1), 0.55, z), _flat(Color(0.13, 0.12, 0.24)))
	# Rohr, unter dem die Figur durchrutscht
	_box(Vector3(8, 0.5, 0.5), Vector3(0, 1.32, -106.6), _flat(Color(0.16, 0.13, 0.28)))
	_box(Vector3(8, 0.06, 0.54), Vector3(0, 1.08, -106.6), _glow(ORANGE, 2.2))
	for side: float in [-3.8, 3.8]:
		_box(Vector3(0.4, 1.6, 0.4), Vector3(side, 0.8, -106.6), _flat(Color(0.16, 0.13, 0.28)))
	for offset: Vector3 in [Vector3(0.25, 1.25, -2.0), Vector3(-0.55, 1.25, -2.2), Vector3(0.1, 1.25, -3.5)]:
		_drones.append(_drone(offset + Vector3(0, 0, -124.6)))


func _drone(at: Vector3) -> Node3D:
	var drone := Node3D.new()
	drone.position = at
	add_child(drone)
	var core := MeshInstance3D.new()
	var shape := SphereMesh.new()
	shape.radius = 0.30
	shape.height = 0.66
	shape.radial_segments = 6
	shape.rings = 2
	shape.material = _flat(Color(0.10, 0.08, 0.18))
	core.mesh = shape
	drone.add_child(core)
	_box(Vector3(0.44, 0.07, 0.62), Vector3.ZERO, _glow(PINK, 2.4), drone)
	return drone

#endregion
