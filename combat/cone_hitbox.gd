class_name ConeHitbox
extends Area3D
## Kegelförmige Trefferzone in Blickrichtung (-Z). "active" wird über
## Keyframes im AnimationPlayer geschaltet. Pro Aktivierung wird jedes Ziel
## höchstens einmal getroffen.

signal target_hit(target: Node3D)

const HEIGHT := 2.0
const ARC_STEPS := 10

@export var active := false:
	set(value):
		if value and not active:
			_already_hit.clear()
		active = value
		_update_debug_mesh()

var show_debug := true:
	set(value):
		show_debug = value
		_update_debug_mesh()

var _already_hit: Array[Node3D] = []

@onready var _shape: CollisionShape3D = $Shape
@onready var _debug_mesh: MeshInstance3D = $DebugMesh


func configure(reach: float, cone_angle: float) -> void:
	var arc := PackedVector2Array()
	var half := deg_to_rad(cone_angle) * 0.5
	for i in ARC_STEPS + 1:
		var a := lerpf(-half, half, float(i) / ARC_STEPS)
		arc.append(Vector2(sin(a), -cos(a)) * reach)

	var points := PackedVector3Array()
	for y: float in [-HEIGHT * 0.5, HEIGHT * 0.5]:
		points.append(Vector3(0.0, y, 0.0))
		for p in arc:
			points.append(Vector3(p.x, y, p.y))
	var convex := ConvexPolygonShape3D.new()
	convex.points = points
	_shape.shape = convex

	var vertices := PackedVector3Array()
	for i in ARC_STEPS:
		vertices.append(Vector3.ZERO)
		vertices.append(Vector3(arc[i].x, 0.0, arc[i].y))
		vertices.append(Vector3(arc[i + 1].x, 0.0, arc[i + 1].y))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_debug_mesh.mesh = mesh


func _physics_process(_delta: float) -> void:
	if not active:
		return
	for body in get_overlapping_bodies():
		if body in _already_hit or not body.has_method("take_hit"):
			continue
		_already_hit.append(body)
		target_hit.emit(body)


func _update_debug_mesh() -> void:
	if _debug_mesh:
		_debug_mesh.visible = active and show_debug
