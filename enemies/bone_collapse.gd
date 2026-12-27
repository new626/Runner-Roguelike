class_name BoneCollapse
extends Node
## Lässt ein Skelett beim Tod in seine Knochen zerfallen. Als Kind `BoneCollapse` ins EnemyModel hängen.
## Kein Ragdoll: Jedes Teil fliegt einzeln, prallt an der Welt ab und bleibt flach liegen.

const GRAVITY := 22.0
const BOUNCE := 0.35
## Teile, die von der Brücke fallen, ruhen ab dieser Tiefe.
const FALL_DEPTH := 30.0
## Loser Knochen und sein Abstand zum Boden. Eltern stehen vor ihren Kindern.
const PIECES := {
	"C_Hips": 0.09, "C_UpperChest": 0.13, "C_Head": 0.10,
	"L_UpperArm": 0.05, "R_UpperArm": 0.03, "L_LowerArm": 0.03, "R_LowerArm": 0.04, "L_Hand": 0.03, "R_Hand": 0.04,
	"L_UpperLeg": 0.03, "R_UpperLeg": 0.03, "L_LowerLeg": 0.05, "R_LowerLeg": 0.03, "L_Foot": 0.04, "R_Foot": 0.04,
}

class Piece:
	var bone: int
	var radius: float
	var pose: Transform3D
	var velocity: Vector3
	var spin: Vector3

var _skeleton: Skeleton3D
var _pieces: Array[Piece] = []


func _ready() -> void:
	set_physics_process(false)


func start(skeleton: Skeleton3D, push: Vector3) -> void:
	_skeleton = skeleton
	_pieces.clear()
	for bone: String in PIECES:
		var piece := Piece.new()
		piece.bone = skeleton.find_bone("J_Bip_" + bone)
		piece.radius = PIECES[bone]
		piece.pose = skeleton.global_transform * skeleton.get_bone_global_pose(piece.bone)
		piece.pose.origin.y = maxf(piece.pose.origin.y, skeleton.global_position.y + piece.radius)
		var out := Vector3(randf_range(-1, 1), 0.0, randf_range(-1, 1))
		piece.velocity = Vector3(push.x, 0.0, push.z) * randf_range(0.2, 0.75) + out * 1.6 + Vector3.UP * randf_range(1.0, 4.5)
		piece.spin = Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * 11.0
		_pieces.append(piece)
	set_physics_process(true)


func stop() -> void:
	if not _pieces.is_empty():
		_skeleton.reset_bone_poses()
	_pieces.clear()
	set_physics_process(false)


func _physics_process(delta: float) -> void:
	var moving := false
	var to_model := _skeleton.global_transform.affine_inverse()
	for piece in _pieces:
		piece.velocity.y -= GRAVITY * delta
		if piece.spin.length() > 0.01:
			piece.pose.basis = Basis(piece.spin.normalized(), piece.spin.length() * delta) * piece.pose.basis
		_move(piece, delta)
		var falling := piece.pose.origin.y > _skeleton.global_position.y - FALL_DEPTH
		moving = moving or falling and (piece.velocity.length() > 0.4 or absf(piece.pose.basis.y.normalized().y) > 0.05)
	for piece in _pieces: # auch liegende Teile, denn der Körper rutscht noch
		_skeleton.set_bone_global_pose(piece.bone, to_model * piece.pose)
	set_physics_process(moving)


func _move(piece: Piece, delta: float) -> void:
	var from := piece.pose.origin
	var step := piece.velocity * delta
	var query := PhysicsRayQueryParameters3D.create(from, from + step + step.normalized() * piece.radius, 1)
	var hit := _skeleton.get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		piece.pose.origin += step
		return
	piece.velocity = piece.velocity.bounce(hit.normal) * BOUNCE
	if hit.normal.y > 0.6:
		piece.pose.origin = hit.position + Vector3.UP * piece.radius
		piece.spin *= 0.6
		_lay_down(piece, delta)


## Am Boden kippt der Knochen (seine Achse ist Y) in die Waagerechte.
func _lay_down(piece: Piece, delta: float) -> void:
	var axis := piece.pose.basis.y.normalized()
	var flat := Vector3(axis.x, 0.0, axis.z)
	flat = flat.normalized() if flat.length() > 0.05 else Vector3.RIGHT
	piece.pose.basis = Basis(Quaternion.IDENTITY.slerp(Quaternion(axis, flat), 1.0 - exp(-12.0 * delta))) * piece.pose.basis
