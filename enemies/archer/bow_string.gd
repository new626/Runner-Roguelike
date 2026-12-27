extends Node
## Zieht im Clip "shoot" Sehne und Pfeil mit der rechten Hand zurück. Kind des EnemyModel, hinter dem
## AnimationPlayer, damit die Hände schon stehen.

## Clip-Zeiten: Hand greift die Sehne, Pfeil fliegt los.
const NOCK_AT := 0.55
const RELEASE_AT := 1.32
const PALM := Vector3(0.0, 0.085, 0.0)
## Im Clip zielt er so viel Grad an der Blickrichtung vorbei.
const AIM_YAW := 18.0
const AIM_TIME := 0.25

var _bones: Skeleton3D
var _string: int
var _nock: int
var _hand: int
var _grip: int

@onready var _model: EnemyModel = get_parent()


func _ready() -> void:
	set_process(false)
	await _model.ready
	_bones = _model.skeleton
	_string = _bones.find_bone("String_1")
	_nock = _bones.find_bone("Nock_1")
	_hand = _bones.find_bone("J_Bip_R_Hand")
	_grip = _bones.find_bone("Blade_1")
	set_process(true)


func _process(delta: float) -> void:
	var clip := _model.player.current_animation
	var yaw := deg_to_rad(-AIM_YAW) if clip == "shoot" else 0.0
	_model.rotation.y = move_toward(_model.rotation.y, yaw, deg_to_rad(AIM_YAW) * delta / AIM_TIME)
	var time := _model.player.current_animation_position if clip else 0.0
	if clip != "shoot" or time < NOCK_AT or time > RELEASE_AT:
		_bones.reset_bone_pose(_string)
		_bones.set_bone_pose_scale(_nock, Vector3.ONE * 0.001)
		return
	var pull := _bones.get_bone_global_pose(_hand) * PALM
	var aim := (_bones.get_bone_global_pose(_grip).origin - pull).normalized()
	var side := aim.cross(Vector3.UP).normalized()
	var pose := Transform3D(Basis(side, aim, side.cross(aim)), pull)
	_bones.set_bone_global_pose(_string, pose)
	_bones.set_bone_global_pose(_nock, pose)
