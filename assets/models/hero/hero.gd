class_name HeroModel
extends Node3D
## Aussehen und Eigenleben der Figur: Toon-Material, Haar- und Stoffphysik, Blinzeln.
## Bewegungen: `play("run")`. Die Namen stehen in tools/hero/build_hero.py (CLIPS).

const TOON := preload("res://shaders/toon.gdshader")
const TOON_BLEND := preload("res://shaders/toon_blend.gdshader")
const OUTLINE := preload("res://shaders/outline.gdshader")
const SKIN_SHADE := Color(0.88, 0.58, 0.62)
## So viele Nachbilder können gleichzeitig zu sehen sein.
const GHOSTS := 8
## Mitte der Faust in jeder Waffe, wie in tools/hero/build_weapons.py.
const GRIP := Vector3(0.07, -0.03, 0.0)
const BLOND_SHADE := Color(0.80, 0.56, 0.46)
## Werte je Material, die vom Standard im Shader abweichen.
const LOOK := {
	"face": {"shade": SKIN_SHADE, "normal_flatten": 0.75, "threshold": 0.36, "rim": 0.15, "cast_shadow": 0.0},
	"skin": {"shade": SKIN_SHADE, "rim": 0.25},
	"mouth": {"shade": SKIN_SHADE, "rim": 0.0},
	"iris": {"shade": Color(0.85, 0.85, 0.95), "normal_flatten": 1.0, "rim": 0.0, "cast_shadow": 0.0},
	"eyewhite": {"shade": Color(0.75, 0.75, 0.88), "normal_flatten": 1.0, "rim": 0.0, "cast_shadow": 0.0},
	"highlight": {"rim": 0.0}, "brow": {"rim": 0.0}, "lash": {"rim": 0.0}, "eyeline": {"rim": 0.0},
	"hair": {"shade": Color(0.55, 0.58, 0.86), "threshold": 0.45, "rim": 0.7},
	"white_hair": {"shade": Color(0.70, 0.64, 0.72), "threshold": 0.45, "rim": 0.3, "cast_shadow": 0.0},
	"blade": {"glow": 3.0},
	"fringe": {"shade": BLOND_SHADE, "threshold": 0.45, "cast_shadow": 0.0},
	"lock": {"shade": BLOND_SHADE, "threshold": 0.45, "cast_shadow": 0.0},
	"lining": {"rim": 0.0}, "cape_in": {"rim": 0.0},
}

## Schattenfarbe, Rim Light und Linien. Die Vorgaben gehören zum Neon-Helden.
@export var shade := Color(0.50, 0.47, 0.72)
@export var rim_color := Color(0.45, 0.75, 1.0)
@export var rim := 0.5
@export var outline_color := Color(0.025, 0.02, 0.05)
@export var outline_width := 0.003
@export_range(0.0, 1.0) var anger := 0.45
@export_range(0.0, 1.0) var glare := 0.0
## Kugel, durch die Haare nicht schwingen.
@export var head_radius := 0.1

@onready var player: AnimationPlayer = find_children("*", "AnimationPlayer", true, false)[0]
@onready var skeleton: Skeleton3D = find_children("*", "Skeleton3D", true, false)[0]
@onready var katana: Node3D = find_children("Katana*", "MeshInstance3D", true, false)[0]
@onready var _face: MeshInstance3D = find_children("Face*", "MeshInstance3D", true, false)[0]

## Die sichtbare Waffe: das Katana aus der Figur oder eine Szene in derselben Hand.
var weapon: Node3D
## Dieselbe Waffe gespiegelt in der linken Hand, sonst null.
var off_hand: Node3D
var _fist: LeftFist
var _carry: ShoulderCarry
var _weapons: Dictionary[PackedScene, Node3D] = {}
var _outline := ShaderMaterial.new()
var _blink := 2.0
var _ghosts: Array[HeroGhost] = []
var _next_ghost := 0


func _ready() -> void:
	_outline.shader = OUTLINE
	_outline.set_shader_parameter("color", outline_color)
	_outline.set_shader_parameter("width", outline_width)
	weapon = katana
	_paint(self)
	_add_springs()
	_add_ghosts()
	expression("brow_angry", anger)
	expression("angry", glare)


## Zeigt eine Waffe in der rechten Hand, null ist das Katana der Figur. pair: eine in jeder Hand.
func show_weapon(scene: PackedScene, pair := false) -> void:
	weapon.hide()
	if off_hand:
		off_hand.hide()
		off_hand = null
	if scene and not _weapons.has(scene):
		var node: Node3D = scene.instantiate()
		node.transform = katana.transform
		katana.get_parent().add_child(node)
		_paint(node)
		_weapons[scene] = node
	weapon = _weapons[scene] if scene else katana
	if not _fist:
		_fist = LeftFist.new()
		skeleton.add_child(_fist)
	_fist.active = pair
	if pair:
		off_hand = _fist.hold(weapon)
	weapon.show()


## Legt die Waffe auf die rechte Schulter: 0 = Haltung der Bewegung, 1 = geschultert.
func shoulder(amount: float) -> void:
	if not _carry:
		if amount == 0.0:
			return
		_carry = ShoulderCarry.new()
		skeleton.add_child(_carry)
		_carry.setup(katana.transform, GRIP)
	_carry.active = amount > 0.0
	_carry.influence = amount
	if weapon != katana:
		weapon.transform = katana.transform.interpolate_with(_carry.weapon_pose, amount)


## Toon-Material für alle Meshes darunter.
func _paint(node: Node) -> void:
	var cache := {}
	for mesh: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		for i in mesh.mesh.get_surface_count():
			var source: BaseMaterial3D = mesh.mesh.surface_get_material(i)
			if not cache.has(source):
				cache[source] = _toon(source)
			mesh.set_surface_override_material(i, cache[source])


func play(animation: StringName, blend := 0.12, speed := 1.0) -> void:
	player.play(animation, blend, speed)


## Wie play(), beginnt aber immer von vorn (oder bei `from` Sekunden).
func restart(animation: StringName, blend := 0.12, speed := 1.0, from := 0.0) -> void:
	player.stop(true)
	player.play(animation, blend, speed)
	player.seek(from, true)


## Lässt ein Nachbild der jetzigen Haltung stehen, z. B. beim Dash.
func spawn_ghost(material: ShaderMaterial, strength: float, fade: float) -> void:
	if _ghosts.is_empty():  # ohne Grafik gibt es keine Nachbilder
		return
	_next_ghost = (_next_ghost + 1) % _ghosts.size()
	_ghosts[_next_ghost].show_pose(skeleton.global_transform, material, strength, fade)


## Formen: angry, joy, surprised, brow_angry, blink, mouth_angry, mouth_open
func expression(shape: StringName, amount: float) -> void:
	_face.set("blend_shapes/" + shape, amount)


func _process(delta: float) -> void:
	_blink -= delta
	if _blink < -0.16:
		_blink = randf_range(1.8, 4.5)
	expression("blink", clampf(1.0 - absf(_blink + 0.08) / 0.08, 0.0, 1.0))


func _toon(source: BaseMaterial3D) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	var blend := source.transparency in [BaseMaterial3D.TRANSPARENCY_ALPHA, BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS]
	mat.shader = TOON_BLEND if blend else TOON
	mat.set_shader_parameter("albedo_tex", source.albedo_texture)
	mat.set_shader_parameter("albedo", source.albedo_color)
	if source.emission_enabled:
		mat.set_shader_parameter("glow_tex", source.emission_texture)
	mat.set_shader_parameter("shade", shade)
	mat.set_shader_parameter("rim_color", rim_color)
	mat.set_shader_parameter("rim", rim)
	var look: Dictionary = LOOK.get(source.resource_name, {})
	for key: String in look:
		mat.set_shader_parameter(key, look[key])
	if blend:
		mat.render_priority = {"eyeline": 1, "lash": 2, "brow": 3, "highlight": 4}.get(source.resource_name, 0)
	else:
		mat.next_pass = _outline
	return mat


func _add_ghosts() -> void:
	if DisplayServer.get_name() == "headless":
		return
	for i in GHOSTS:
		var ghost := HeroGhost.new()
		add_child(ghost)
		ghost.setup(skeleton.find_children("*", "MeshInstance3D", false, false))
		_ghosts.append(ghost)


func _add_springs() -> void:
	var sim := SpringBoneSimulator3D.new()
	skeleton.add_child(sim)
	for side in ["L", "R"]:
		_collider(sim, "J_Bip_%s_UpperLeg" % side, Vector3(0, -0.19, 0), 0.085, 0.44)
		_collider(sim, "J_Bip_%s_LowerLeg" % side, Vector3(0, -0.2, 0), 0.07, 0.44)
	_collider(sim, "J_Bip_C_Chest", Vector3(0, 0.02, 0.01), 0.14, 0.46)
	_collider(sim, "J_Bip_C_Head", Vector3(0, 0.1, 0), head_radius, head_radius * 2.2)
	for bone in skeleton.get_bone_count():
		var bone_name := skeleton.get_bone_name(bone)
		var parent := skeleton.get_bone_parent(bone)
		var parent_name := skeleton.get_bone_name(parent) if parent >= 0 else ""
		if bone_name.begins_with("HairJoint") and not parent_name.begins_with("HairJoint"):
			_spring(sim, bone, 0.02, 1.8, 0.5, 0.3)
		elif bone_name.begins_with("Scarf") and bone_name.ends_with("_0"):
			_spring(sim, bone, 0.02, 0.35, 0.45, 2.2)
		elif bone_name.begins_with("Coat") and bone_name.ends_with("_0"):
			_spring(sim, bone, 0.035, 0.9, 0.5, 2.6)
		elif bone_name.begins_with("Cape") and bone_name.ends_with("_0"):
			_spring(sim, bone, 0.03, 1.6, 0.75, 1.2)
		elif bone_name == "Charm_0":
			_spring(sim, bone, 0.012, 0.6, 0.4, 3.0)


func _spring(sim: SpringBoneSimulator3D, bone: int, radius: float, stiffness: float, drag: float, gravity: float) -> void:
	var end := bone
	while skeleton.get_bone_children(end).size() > 0:
		end = skeleton.get_bone_children(end)[0]
	if end == bone:
		return
	var i := sim.setting_count
	sim.setting_count = i + 1
	sim.set_root_bone(i, bone)
	sim.set_end_bone(i, end)
	sim.set_extend_end_bone(i, true)
	sim.set_end_bone_length(i, 0.08)
	sim.set_radius(i, radius)
	sim.set_stiffness(i, stiffness)
	sim.set_drag(i, drag)
	sim.set_gravity(i, gravity)
	sim.set_enable_all_child_collisions(i, true)


func _collider(sim: SpringBoneSimulator3D, bone: String, offset: Vector3, radius: float, height: float) -> void:
	var shape := SpringBoneCollisionCapsule3D.new()
	sim.add_child(shape)
	shape.bone_name = bone
	shape.position_offset = offset
	shape.radius = radius
	shape.height = height
