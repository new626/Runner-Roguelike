class_name Arrow
extends CharacterBody3D
## Langsamer Pfeil. Trifft die Figur, bleibt in Wänden stecken und fliegt nach einem Schlag der Figur
## zum Schützen zurück. Liegt auf der Ebene "Geschosse", die nur die Trefferzone der Figur sieht.

const SPEED := 13.0
const RETURN_SPEED := 30.0
const RETURN_DAMAGE := 20
const LIFETIME := 3.0
const STUCK_TIME := 1.5
const CHEST := Vector3(0.0, 1.05, 0.0)
const WORLD := 1
const PLAYER := 2
const ENEMIES := 4

@export var return_glow: Material

var _attack: EnemyAttack
var _shooter: MeleeEnemy
var _flight := Vector3.ZERO
var _targets := PLAYER
var _time_left := LIFETIME

@onready var _trail: MeshInstance3D = $Schweif


## Fliegt in Blickrichtung des Schützen; nur die Höhe richtet sich nach der Figur.
static func shoot(attack: EnemyAttack, shooter: MeleeEnemy, from: Vector3, player: Player) -> void:
	var arrow: Arrow = attack.projectile.instantiate()
	arrow._attack = attack
	arrow._shooter = shooter
	shooter.get_parent().add_child(arrow)
	var goal := player.global_position + CHEST
	var forward := -shooter.global_basis.z
	forward.y = (goal.y - from.y) / maxf(Vector2(goal.x - from.x, goal.z - from.z).length(), 1.0)
	arrow._fly(from, forward.normalized() * SPEED)
	player.respawned.connect(arrow.queue_free)


## Zählt für die Figur wie ein Ziel, siehe Player._on_target_hit.
func is_alive() -> bool:
	return _targets == PLAYER and not _flight.is_zero_approx()


## Die Figur schlägt den Pfeil zurück.
func take_hit(_damage: int, _knockback: Vector3, _hit_stop: float) -> void:
	if not is_alive():
		return
	_targets = ENEMIES
	_time_left = LIFETIME
	_trail.material_override = return_glow
	var goal := _shooter.global_position + CHEST if is_instance_valid(_shooter) else global_position - _flight
	_fly(global_position, (goal - global_position).normalized() * RETURN_SPEED)


func _fly(from: Vector3, flight: Vector3) -> void:
	_flight = flight
	look_at_from_position(from, from + flight)
	reset_physics_interpolation()


func _physics_process(delta: float) -> void:
	_time_left -= delta
	if _time_left <= 0.0:
		queue_free()
		return
	if _flight.is_zero_approx():
		return
	var step := _flight * delta
	var query := PhysicsRayQueryParameters3D.create(global_position, global_position + step, WORLD | _targets)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		global_position += step
	elif hit.collider.has_method("take_hit"):
		_strike(hit.collider, step)
	else:
		global_position = hit.position
		_flight = Vector3.ZERO
		_time_left = STUCK_TIME
		_trail.hide()


func _strike(target: Node3D, step: Vector3) -> void:
	var push := _flight.normalized() * _attack.knockback
	if _targets == ENEMIES:
		target.take_hit(RETURN_DAMAGE, push, _attack.hit_stop)
		queue_free()
	elif target.take_hit(_attack.damage, push + Vector3.UP * 2.0, _attack.hit_stop):
		queue_free()
	else: # im Dash geht er durch die Figur hindurch
		global_position += step
