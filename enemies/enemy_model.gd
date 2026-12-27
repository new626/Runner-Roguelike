class_name EnemyModel
extends Node3D
## Aussehen und Eigenleben eines Gegners: Toon-Material, Stoffphysik, drehender Donnerring.
## Bewegungen: `play("attack_1")`. Die Namen stehen in tools/enemies/build_enemies.py (*_CLIPS).

const TOON := preload("res://shaders/toon.gdshader")
const OUTLINE := preload("res://shaders/outline.gdshader")
const SHADOW_TINT := Color(0.42, 0.30, 0.62)
## Steifheit, Dämpfung, Schwere je Knochenkette.
const SPRINGS := {"Sash": [0.35, 0.45, 1.6], "Coat": [0.9, 0.5, 2.6], "Mane": [2.6, 0.5, 1.2]}

@export var rim_color := Color(1.0, 0.35, 0.65)
@export var glow := 2.6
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


func _ready() -> void:
	var outline := ShaderMaterial.new()
	outline.shader = OUTLINE
	outline.set_shader_parameter("width", 0.003 * bulk)
	for mesh: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		for i in mesh.mesh.get_surface_count():
			mesh.set_surface_override_material(i, _toon(mesh.mesh.surface_get_material(i), outline))
	skeleton.add_child(blade)
	blade.bone_name = "Blade_1"
	_add_springs()


func play(animation: StringName, blend := 0.12, speed := 1.0) -> void:
	player.play(animation, blend, speed)


## Wie play(), beginnt aber immer von vorn.
func restart(animation: StringName, blend := 0.12, speed := 1.0) -> void:
	player.stop(true)
	player.play(animation, blend, speed)


func _process(delta: float) -> void:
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
	# UV.y läuft im Teil von hell (oben) nach dunkel (unten)
	mat.set_shader_parameter("albedo_tex", _ramp(color, color * SHADOW_TINT))
	if source.resource_name == "mask": # Helm und Kapuze sollen das Gesicht nicht verdunkeln
		mat.set_shader_parameter("cast_shadow", 0.0)
		mat.set_shader_parameter("threshold", 0.42)
	if source.resource_name == "glow":
		mat.set_shader_parameter("glow_tex", _ramp(color, color))
		mat.set_shader_parameter("glow", glow)
	else:
		mat.next_pass = outline
	return mat


func _ramp(top: Color, bottom: Color) -> GradientTexture2D:
	var ramp := GradientTexture2D.new()
	ramp.gradient = Gradient.new()
	ramp.gradient.colors = [Color(top, 1.0), Color(bottom, 1.0)]
	ramp.width = 4
	ramp.height = 64
	ramp.fill_to = Vector2(0, 1)
	return ramp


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
