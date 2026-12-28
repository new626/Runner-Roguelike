class_name ShoulderCarry
extends SkeletonModifier3D
## Trägt eine lange Waffe auf der rechten Schulter: hält den rechten Arm fest am Brustkorb,
## Beine und linker Arm folgen weiter der Bewegung. `influence` blendet zur Bewegung zurück.

const ARM: Array[String] = ["J_Bip_R_Shoulder", "J_Bip_R_UpperArm", "J_Bip_R_LowerArm", "J_Bip_R_Hand"]
## Vom Schultergelenk aus, Blick nach -Z: Faust vor der Brust, Schaft über die Schulter nach hinten oben.
const FIST := Vector3(0.03, -0.10, -0.27)
const SHAFT := Vector3(0.0, 0.60, 0.80)
const ELBOW_HINT := Vector3(0.45, -1.0, 0.15)
## Richtung des Blatts: quer hinter dem Kopf, von hinten gut zu sehen.
const BLADE := Vector3(-1.0, -0.35, 0.0)

## Lage der Waffe in der getragenen Hand.
var weapon_pose: Transform3D
var _bones: Array[int] = []
var _turns: Array[Quaternion] = []


## Rechnet die Armhaltung einmal aus. In der Ruhepose sind alle Knochen ungedreht.
## held ist die Lage der Waffe in der Hand, grip die Mitte der Faust in der Waffe.
func setup(held: Transform3D, grip: Vector3) -> void:
	var skeleton := get_skeleton()
	var at: Array[Vector3] = []
	for bone in ARM:
		_bones.append(skeleton.find_bone(bone))
		at.append(skeleton.get_bone_global_rest(_bones[-1]).origin)
	var upper := at[2] - at[1]
	var lower := at[3] - at[2]
	var shaft := SHAFT.normalized()

	# Die Finger zeigen so gut es geht den Unterarm entlang.
	var fingers := (FIST - ELBOW_HINT.normalized() * upper.length()).normalized()
	var hand := _frame(shaft, fingers) * _frame(held.basis * Vector3.FORWARD, lower).inverse()
	var wrist := FIST - hand * (held * grip)
	var reach := minf(wrist.length(), (upper.length() + lower.length()) * 0.99)
	var along := wrist.normalized()
	var side := (ELBOW_HINT - along * ELBOW_HINT.dot(along)).normalized()
	var near := (upper.length_squared() - lower.length_squared() + reach * reach) / (2.0 * reach)
	var elbow := along * near + side * sqrt(maxf(upper.length_squared() - near * near, 0.0))
	var upper_turn := Quaternion(upper.normalized(), elbow.normalized())
	var lower_turn := Quaternion(lower.normalized(), (along * reach - elbow).normalized())
	_turns = [Quaternion.IDENTITY, upper_turn, upper_turn.inverse() * lower_turn,
			lower_turn.inverse() * hand.get_rotation_quaternion()]

	# Der Schaft dreht sich in der Faust, bis das Blatt richtig steht.
	var now := hand * held.basis * Vector3.RIGHT
	var roll := now.signed_angle_to(BLADE - shaft * BLADE.dot(shaft), shaft)
	var turn := Basis(Vector3.FORWARD, roll)
	weapon_pose = held * Transform3D(turn, grip - turn * grip)


func _process_modification_with_delta(_delta: float) -> void:
	var skeleton := get_skeleton()
	for i in _bones.size():
		skeleton.set_bone_pose_rotation(_bones[i], _turns[i])
	# Beugt sie sich beim Laufen vor, bleibt die Waffe fast in ihrer Lage. Beim Überschlag dreht sie mit.
	var chest := skeleton.get_bone_global_pose(skeleton.get_bone_parent(_bones[0])).basis.orthonormalized()
	var upright := Quaternion(chest.y, Vector3.UP) * chest.get_rotation_quaternion()
	var steady := chest.get_rotation_quaternion().slerp(upright, 0.85 * smoothstep(0.2, 0.6, chest.y.y))
	skeleton.set_bone_pose_rotation(_bones[1], chest.get_rotation_quaternion().inverse() * steady * _turns[1])


static func _frame(shaft: Vector3, fingers: Vector3) -> Basis:
	var x := (fingers - shaft * fingers.dot(shaft)).normalized()
	return Basis(x, shaft.normalized().cross(x), shaft.normalized())
