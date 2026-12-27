class_name EnemyModel
extends Node3D
## Aussehen und Eigenleben eines Gegners: Toon-Material, Stoffphysik, drehender Donnerring.
## Bewegungen: `play("attack_1")`. Die Namen stehen in tools/enemies/build_enemies.py (*_CLIPS).

const TOON := preload("res://shaders/toon.gdshader")
const OUTLINE := preload("res://shaders/outline.gdshader")
const SHADOW_TINT := Color(0.42, 0.30, 0.62)
## Steifheit, Dämpfung, Schwere je Knochenkette.
const SPRINGS := {"Sash": [0.35, 0.45, 1.6], "Coat": [0.9, 0.5, 2.6], "Cape": [0.7, 0.45, 2.4], "Mane": [2.6, 0.5, 1.2]}

@export var rim_color := Color(1.0, 0.35, 0.65)
@export var glow := 2.6
@export var rim := 0.5
## Pinselstruktur auf Metall und Stoff, 0 = glatt.
@export var brush := 0.0
## Wie stark die Runenenergie atmet, 0 = gleichmäßig.
@export var pulse := 0.0
## Größe der Figur gegenüber dem Helden, für Linienstärke und Stoffphysik.
@export var bulk := 1.0
## Klingenlänge ab dem Knoten `blade`, die Klinge zeigt dort nach +Y.
@export var blade_length := 0.78

@onready var player: AnimationPlayer = find_children("*", "AnimationPlayer", true, false)[0]
@onready var skeleton: Skeleton3D = find_children("*", "Skeleton3D", true, false)[0]
@onready var _halo := skeleton.find_bone("Halo_1")

## Sitzt am Klingenansatz, für Leuchtspur und Trefferzone.
var blade := BoneAttachment3D.new()
var _spin := 0.0
var _time := 0.0
var _boost := 1.0
## Leuchtende Materialien mit ihrer Grundstärke und alle übrigen.
var _glowing: Dictionary[ShaderMaterial, float] = {}
var _solid: Array[ShaderMaterial] = []
var _shards: Array[int] = []

@onready var _collapse := get_node_or_null("BoneCollapse") as BoneCollapse


func _ready() -> void:
	var outline := ShaderMaterial.new()
	outline.shader = OUTLINE
	outline.set_shader_parameter("width", 0.003 * bulk)
	for mesh: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		for i in mesh.mesh.get_surface_count():
			mesh.set_surface_override_material(i, _toon(mesh.mesh.surface_get_material(i), outline))
	skeleton.add_child(blade)
	blade.bone_name = "Blade_1"
	for bone in skeleton.get_bone_count():
		if skeleton.get_bone_name(bone).begins_with("Shard"):
			_shards.append(bone)
	_add_springs()


func play(animation: StringName, blend := 0.12, speed := 1.0) -> void:
	player.play(animation, blend, speed)


## Wie play(), beginnt aber immer von vorn.
func restart(animation: StringName, blend := 0.12, speed := 1.0, from := 0.0) -> void:
	if _collapse:
		_collapse.stop()
	player.stop(true)
	player.play(animation, blend, speed)
	player.seek(from, true)


## Zerfällt mit einem Kind `BoneCollapse` in Knochen, sonst läuft der Clip "death".
func die(push: Vector3) -> void:
	if _collapse:
		player.stop(true)
		_collapse.start(skeleton, push)
	else:
		restart(&"death", 0.08)


## Helligkeit der Runenenergie: höher beim Ausholen, 0 = erloschen.
func set_boost(amount: float) -> void:
	_boost = amount


## Weißes Aufblitzen bei einem Treffer.
func set_flash(amount: float) -> void:
	for mat in _solid:
		mat.set_shader_parameter("rim", lerpf(rim, 14.0, amount))
		mat.set_shader_parameter("shade", SHADOW_TINT.lightened(lerpf(0.15, 1.0, amount)))


func _process(delta: float) -> void:
	_time += delta
	var breath := _boost * (1.0 + pulse * sin(_time * 3.1) * sin(_time * 1.3))
	for mat in _glowing:
		mat.set_shader_parameter("glow", _glowing[mat] * breath)
	for i in _shards.size(): # Splitter schweben
		var home := skeleton.get_bone_rest(_shards[i])
		var drift := Vector3(sin(_time * 1.3 + i * 2.0), sin(_time * 1.7 + i), cos(_time * 1.1 + i * 3.0)) * 0.018 * bulk
		skeleton.set_bone_pose_position(_shards[i], home.origin + drift)
		skeleton.set_bone_pose_rotation(_shards[i], home.basis.get_rotation_quaternion() * Quaternion(Vector3.UP, sin(_time * 0.8 + i) * 0.5))
	if _halo < 0:
		return
	_spin = fmod(_spin + delta * 0.5, TAU)
	var rest := skeleton.get_bone_rest(_halo).basis.get_rotation_quaternion()
	skeleton.set_bone_pose_rotation(_halo, rest * Quaternion(Vector3.UP, _spin))


func _toon(source: BaseMaterial3D, outline: ShaderMaterial) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	var color := source.albedo_color
	mat.shader = TOON
	mat.set_shader_parameter("shade", SHADOW_TINT.lightened(0.15))
	mat.set_shader_parameter("rim_color", rim_color)
	mat.set_shader_parameter("rim", rim)
	# UV.y läuft im Teil von hell (oben) nach dunkel (unten)
	var glowing := source.resource_name in ["glow", "ember"]
	mat.set_shader_parameter("albedo_tex", _ramp(color, color * SHADOW_TINT, 0.0 if glowing else brush))
	if source.resource_name == "mask": # Helm und Kapuze sollen das Gesicht nicht verdunkeln
		mat.set_shader_parameter("cast_shadow", 0.0)
		mat.set_shader_parameter("threshold", 0.42)
	if glowing:
		mat.set_shader_parameter("glow_tex", _ramp(color, color))
		_glowing[mat] = glow * (0.35 if source.resource_name == "ember" else 1.0)
	else:
		mat.next_pass = outline
		_solid.append(mat)
	return mat


## Farbverlauf von oben nach unten, mit brush > 0 dazu harte, schräge Pinselstriche.
func _ramp(top: Color, bottom: Color, strokes := 0.0) -> Texture2D:
	var noise := FastNoiseLite.new()
	noise.frequency = 0.05
	var size := Vector2i(128, 128) if strokes > 0.0 else Vector2i(4, 64)
	var image := Image.create(size.x, size.y, false, Image.FORMAT_RGB8)
	for y in size.y:
		for x in size.x:
			var color := top.lerp(bottom, float(y) / size.y)
			if strokes > 0.0:
				# Auf dem Kreis abgetastet, damit die Struktur waagerecht nahtlos ist
				var angle := TAU * (x + y * 0.4) / size.x
				var value := noise.get_noise_3d(cos(angle) * 42.0, sin(angle) * 42.0, y * 1.1)
				color = color.lightened(strokes) if value > 0.26 else color.darkened(strokes * 1.6) if value < -0.26 else color
			image.set_pixel(x, y, color)
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


func _add_springs() -> void:
	var sim := SpringBoneSimulator3D.new()
	skeleton.add_child(sim)
	for side in ["L", "R"]:
		_collider(sim, "J_Bip_%s_UpperLeg" % side, Vector3(0, 0.2, 0), 0.12, 0.5)
		_collider(sim, "J_Bip_%s_LowerLeg" % side, Vector3(0, 0.2, 0), 0.10, 0.5)
	_collider(sim, "J_Bip_C_UpperChest", Vector3(0, 0.02, 0), 0.17, 0.46)
	for bone in skeleton.get_bone_count():
		var bone_name := skeleton.get_bone_name(bone)
		var kind := bone_name.left(4)
		if SPRINGS.has(kind) and bone_name.ends_with("_1"):
			var values: Array = SPRINGS[kind]
			_spring(sim, bone, values[0], values[1], values[2])


func _spring(sim: SpringBoneSimulator3D, bone: int, stiffness: float, drag: float, gravity: float) -> void:
	var end := bone
	while skeleton.get_bone_children(end).size() > 0:
		end = skeleton.get_bone_children(end)[0]
	var i := sim.setting_count
	sim.setting_count = i + 1
	sim.set_root_bone(i, bone)
	sim.set_end_bone(i, end)
	sim.set_extend_end_bone(i, true)
	sim.set_end_bone_length(i, 0.12 * bulk)
	sim.set_radius(i, 0.03 * bulk)
	sim.set_stiffness(i, stiffness)
	sim.set_drag(i, drag)
	sim.set_gravity(i, gravity)
	sim.set_enable_all_child_collisions(i, true)


func _collider(sim: SpringBoneSimulator3D, bone: String, offset: Vector3, radius: float, height: float) -> void:
	var shape := SpringBoneCollisionCapsule3D.new()
	sim.add_child(shape)
	shape.bone_name = bone
	shape.position_offset = offset * bulk
	shape.radius = radius * bulk
	shape.height = height * bulk
