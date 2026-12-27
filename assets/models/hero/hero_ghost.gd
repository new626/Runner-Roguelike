class_name HeroGhost
extends Node3D
## Eingefrorene Kopie der Figur als Nachbild. Teilt sich die Meshes mit ihr und kopiert nur
## die Knochen auf der Grafikkarte; die Haltung in ein neues Mesh zu backen ruckelt sichtbar.

var _pairs: Array[Array] = []  # je Mesh: Vorlage, Kopie, eigenes Skelett (RID)
var _material: ShaderMaterial
var _source: ShaderMaterial
var _tween: Tween


func setup(meshes: Array[Node]) -> void:
	top_level = true
	visible = false
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	for mesh: MeshInstance3D in meshes:
		var copy := MeshInstance3D.new()
		copy.mesh = mesh.mesh
		copy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(copy)
		var bones := RenderingServer.skeleton_create()
		RenderingServer.skeleton_allocate_data(bones, mesh.skin.get_bind_count())
		RenderingServer.instance_attach_skeleton(copy.get_instance(), bones)
		_pairs.append([mesh, copy, bones])


func show_pose(at: Transform3D, material: ShaderMaterial, strength: float, fade: float) -> void:
	if _source != material:
		_source = material
		_material = material.duplicate()
		for pair in _pairs:
			pair[1].material_override = _material
	for pair in _pairs:
		var from: RID = pair[0].get_skin_reference().get_skeleton()
		for i in RenderingServer.skeleton_get_bone_count(pair[2]):
			RenderingServer.skeleton_bone_set_transform(pair[2], i, RenderingServer.skeleton_bone_get_transform(from, i))
	global_transform = at
	visible = true
	if _tween:
		_tween.kill()
	_material.set_shader_parameter("strength", strength)
	_tween = create_tween()
	_tween.tween_property(_material, "shader_parameter/strength", 0.0, fade)
	_tween.tween_callback(hide)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		for pair in _pairs:
			RenderingServer.free_rid(pair[2])
