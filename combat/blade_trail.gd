class_name BladeTrail
extends MeshInstance3D
## Leuchtspur hinter einer Klinge. `blade` ist der Knoten der Waffe,
## base_offset und tip_offset sind Klingenanfang und Spitze darin.

const LIFETIME := 0.13
const SUBSTEPS := 4

@export var base_offset := Vector3(0.07, -0.03, -0.30)
@export var tip_offset := Vector3(0.015, -0.03, -0.875)
@export var color := Color(0.15, 0.75, 1.0)

var blade: Node3D
var emitting := false

## Je Eintrag: Klingenanfang, Spitze, Alter; neueste zuerst.
var _points: Array[Array] = []
var _geometry := ImmediateMesh.new()


func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	mesh = _geometry
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	extra_cull_margin = 16384.0
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.vertex_color_use_as_albedo = true
	material.albedo_color = Color(2.2, 2.2, 2.2)
	material_override = material


## Spur an eine andere Waffe hängen, ohne die alte Spur mit ihr zu verbinden.
func start_new(new_blade: Node3D, base: Vector3, tip: Vector3) -> void:
	blade = new_blade
	base_offset = base
	tip_offset = tip
	_points.clear()


## Spur an die Klinge eines Gegners hängen. Sie wird erst gezeichnet, wenn dessen Knochen
## fertig sind, sonst hinkt sie ein Bild hinterher.
func follow(model: EnemyModel) -> void:
	blade = model.blade
	base_offset = Vector3(0, model.blade_length * 0.5, 0)
	tip_offset = Vector3(0, model.blade_length, 0)
	set_process(false)
	model.skeleton.skeleton_updated.connect(func() -> void: _process(get_process_delta_time()))


func _process(delta: float) -> void:
	for point in _points:
		point[2] += delta
	while not _points.is_empty() and _points[-1][2] > LIFETIME:
		_points.pop_back()
	if emitting and blade:
		var pose := blade.global_transform
		_points.push_front([pose * base_offset, pose * tip_offset, 0.0])
	_rebuild()


func _rebuild() -> void:
	_geometry.clear_surfaces()
	if _points.size() < 3:
		return
	_geometry.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in _points.size() - 1:
		var before: Array = _points[maxi(i - 1, 0)]
		var a: Array = _points[i]
		var b: Array = _points[i + 1]
		var after: Array = _points[mini(i + 2, _points.size() - 1)]
		for step in SUBSTEPS:
			var t := float(step) / SUBSTEPS
			var fade := 1.0 - lerpf(a[2], b[2], t) / LIFETIME
			fade *= fade
			for side in 2:
				# Außen hell und fast weiß, innen auslaufend.
				var tint := color.lerp(Color.WHITE, 0.55 * fade) if side == 1 else color
				tint.a = fade if side == 1 else 0.0
				_geometry.surface_set_color(tint)
				_geometry.surface_add_vertex(
						(a[side] as Vector3).cubic_interpolate(b[side], before[side], after[side], t))
	_geometry.surface_end()
