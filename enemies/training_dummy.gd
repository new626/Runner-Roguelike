class_name TrainingDummy
extends CharacterBody3D
## Trainingspuppe: nimmt Treffer an, fliegt zurück und steht wieder auf.

const FRICTION := 26.0
const GRAVITY := 38.0
const FLASH_TIME := 0.12

@export var max_health := 60
@export var respawn_delay := 2.5

var health := 0

var _home := Vector3.ZERO
var _hit_stop := 0.0
var _flash := 0.0
var _respawn := 0.0

@onready var _mesh: MeshInstance3D = $Mesh
@onready var _label: Label3D = $Health
@onready var _shape: CollisionShape3D = $Shape
@onready var _material: StandardMaterial3D = _mesh.get_active_material(0).duplicate()


func _ready() -> void:
	_mesh.material_override = _material
	_home = global_position
	_revive()


func is_alive() -> bool:
	return health > 0


func take_hit(damage: int, knockback: Vector3, hit_stop: float) -> void:
	if not is_alive():
		return
	health = maxi(health - damage, 0)
	velocity = knockback
	_hit_stop = hit_stop
	_flash = FLASH_TIME
	_material.emission_enabled = true
	_label.text = str(health)
	if health == 0:
		_respawn = respawn_delay
		_shape.set_deferred("disabled", true)
		_label.hide()


func _physics_process(delta: float) -> void:
	_flash -= delta
	if _flash <= 0.0:
		_material.emission_enabled = false

	if _hit_stop > 0.0:
		_hit_stop -= delta
		return

	if not is_alive():
		# Umfallen und verschwinden, danach am Startplatz neu aufstellen.
		_mesh.rotation.x = move_toward(_mesh.rotation.x, -PI * 0.5, delta * 9.0)
		_mesh.position.y = move_toward(_mesh.position.y, 0.4, delta * 4.0)
		_respawn -= delta
		if _respawn <= 0.0:
			_revive()
		return

	var flat := Vector3(velocity.x, 0.0, velocity.z).move_toward(Vector3.ZERO, FRICTION * delta)
	velocity = Vector3(flat.x, velocity.y - GRAVITY * delta, flat.z)
	move_and_slide()
	if global_position.y < _home.y - 6.0:
		_revive()


func _revive() -> void:
	health = max_health
	velocity = Vector3.ZERO
	global_position = _home
	reset_physics_interpolation()
	_mesh.rotation.x = 0.0
	_mesh.position.y = 0.9
	_shape.set_deferred("disabled", false)
	_label.text = str(health)
	_label.show()
