class_name LeftFist
extends SkeletonModifier3D
## Zweite Waffe: schließt die linke Hand wie die rechte und hält darin deren Spiegelbild.
## Die Bewegungen lassen die linke Hand sonst offen.

const MIRROR := Transform3D(Basis.FLIP_X)

var _hand := BoneAttachment3D.new()
var _held: Dictionary[Node3D, Node3D] = {}
## Je Fingerglied: linker und rechter Knochen.
var _fingers: Array[Vector2i] = []


func _ready() -> void:
	var skeleton := get_skeleton()
	skeleton.add_child(_hand)
	_hand.bone_name = "J_Bip_L_Hand"
	for finger: String in ["Thumb", "Index", "Middle", "Ring", "Little"]:
		for i in range(1, 4):
			_fingers.append(Vector2i(skeleton.find_bone("J_Bip_L_%s%d" % [finger, i]),
					skeleton.find_bone("J_Bip_R_%s%d" % [finger, i])))


## Gibt das Spiegelbild einer Waffe der rechten Hand zurück.
func hold(weapon: Node3D) -> Node3D:
	if not _held.has(weapon):
		var copy: Node3D = weapon.duplicate()
		copy.transform = MIRROR * weapon.transform
		_hand.add_child(copy)
		_held[weapon] = copy
	_held[weapon].show()
	return _held[weapon]


func _process_modification_with_delta(_delta: float) -> void:
	var skeleton := get_skeleton()
	for pair in _fingers:
		var turn := skeleton.get_bone_pose_rotation(pair.y)
		skeleton.set_bone_pose_rotation(pair.x, Quaternion(turn.x, -turn.y, -turn.z, turn.w))
