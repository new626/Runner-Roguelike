class_name Cloister
extends Node3D
## Verfallener Kreuzgang im Mondlicht, baut sich selbst: runder Hof, 11 m Radius, Boden bei y = 0.

const RADIUS := 11.0

## Eigener Zufall: seed() würde auch die Angriffe der Gegner festlegen.
var _rng := RandomNumberGenerator.new()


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


func _ready() -> void:
	_rng.seed = 5
	_add_collision()
	var tiles := [_stone(Color(0.20, 0.19, 0.25)), _stone(Color(0.17, 0.165, 0.22)), _stone(Color(0.23, 0.215, 0.27))]
	for x in range(-9, 10):
		for z in range(-10, 9):
			var tilt := Basis(Vector3(_rng.randf_range(-1, 1), 0, _rng.randf_range(-1, 1)).normalized(), _rng.randf_range(0, 0.012))
			_box(Vector3(1.37, 0.3, 1.37), Transform3D(tilt, Vector3(x * 1.4, -0.15, z * 1.4)), tiles[_rng.randi() % tiles.size()])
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
		var height := _rng.randf_range(22, 40)
		var at := Vector3(sin(angle), 0, cos(angle)) * _rng.randf_range(48, 62)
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


func _add_collision() -> void:
	var walls := StaticBody3D.new()
	add_child(walls)
	_solid(walls, Vector3(40, 1, 40), Transform3D(Basis(), Vector3(0, -0.5, 0)))
	for i in 16:
		var turn := Basis(Vector3.UP, TAU * i / 16.0)
		_solid(walls, Vector3(5, 12, 1), Transform3D(turn, turn * Vector3(0, 6, RADIUS + 0.5)))


func _solid(parent: Node3D, size: Vector3, at: Transform3D) -> void:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.transform = at
	parent.add_child(shape)
