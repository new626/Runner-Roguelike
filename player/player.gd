class_name Player
extends CharacterBody3D
## Spielfigur. Hält gemeinsame Werte und Hilfsfunktionen, die eigentliche
## Logik liegt in den Zuständen unter "States".

signal attack_started(attack: AttackData)
signal hit_landed(attack: AttackData)
signal weapon_changed(weapon: WeaponData)
signal jumped(is_double: bool)
signal landed(fall_speed: float)
signal slid
## Die Figur liegt am Boden und steht in dieser Zeit auf.
signal woke(duration: float)
signal hurt(damage: int)
## Die Sterbebewegung ist vorbei, jetzt darf neu gestartet werden.
signal died
signal respawned

const ATTACK_BUFFER := 0.25
const MAX_HEALTH := 100
## Unverwundbar nach einem Treffer, in Sekunden.
const HURT_PROTECTION := 0.9
## Abstand von der Körpermitte, in dem eine Wand zum Wallrun reicht.
const WALL_REACH := 0.85
const STAND_HEIGHT := 1.8
const LOW_HEIGHT := 0.9
const LOCK_ON_RANGE := 5.5
const LOCK_ON_CONE := 60.0
## "Weicher" Lock-on: höchstens so viel Grad wird ein Schlag korrigiert.
const LOCK_ON_MAX_TURN := 35.0

@export var stats: MovementStats
## Getragene Waffen. Gewechselt wird der Reihe nach.
@export var weapons: Array[WeaponData]
## Wird von den Angriffs-Animationen per Keyframe geschaltet.
@export var chain_open := false

var camera_rig: CameraRig
var state: PlayerState
var weapon: WeaponData
var facing_yaw := 0.0
## MAX_HEALTH plus gekaufte Runen.
var max_health := MAX_HEALTH
var damage_factor := 1.0
var health := MAX_HEALTH

var coyote_left := 0.0
var jump_buffer_left := 0.0
var attack_buffer_left := 0.0
var dash_buffer_left := 0.0
var dash_cooldown_left := 0.0
var invulnerable_left := 0.0
var air_jumps_left := 0
var air_dashes_left := 0
var wall_jump_lock_left := 0.0
var slide_buffer_left := 0.0
var slide_cooldown_left := 0.0
## Flache Kollision. Bleibt nach dem Rutschen, bis über der Figur Platz ist.
var is_low := false
## Wand beim Wallrun: -1 links, 1 rechts, 0 keine.
var wall_side := 0
## Zuletzt benutzte Wand. Dieselbe zählt erst nach einer Landung wieder.
var wall_normal := Vector3.ZERO

var _hit_stop_left := 0.0
var _can_cut_jump := false
var _attack: AttackData
var _switch_queued := false

@onready var hitbox: ConeHitbox = $Visual/ConeHitbox
@onready var momentum: Momentum = $Momentum
@onready var _visual: Node3D = $Visual
@onready var _shape: CollisionShape3D = $Shape
@onready var _states: Node = $States
@onready var _animation: AnimationPlayer = $AnimationPlayer


func _ready() -> void:
	for child: PlayerState in _states.get_children():
		child.player = self
	hitbox.target_hit.connect(_on_target_hit)
	equip(weapons[Progress.weapon] if Progress.weapon < weapons.size() else weapons[0])
	apply_progress()
	change_state(&"Air")


func _physics_process(delta: float) -> void:
	_read_buttons()
	if _hit_stop_left > 0.0:
		_hit_stop_left -= delta
		if _hit_stop_left > 0.0:
			return
		_animation.speed_scale = 1.0

	_try_switch_weapon()
	if is_low and state.name != &"Slide" and can_stand():
		_set_height(STAND_HEIGHT)
	state.tick(delta)
	var was_airborne := not is_on_floor()
	var fall_speed := -velocity.y
	move_and_slide()
	if was_airborne and is_on_floor():
		landed.emit(fall_speed)
	_tick_timers(delta)
	if is_on_floor():
		coyote_left = stats.coyote_time
		air_jumps_left = stats.air_jumps
		air_dashes_left = stats.air_dashes
		wall_normal = Vector3.ZERO
	_visual.rotation.y = facing_yaw


func change_state(state_name: StringName) -> void:
	if state:
		state.exit()
	state = _states.get_node(NodePath(state_name))
	state.enter()


func free_state() -> StringName:
	return &"Ground" if is_on_floor() else &"Air"


func is_invulnerable() -> bool:
	return invulnerable_left > 0.0


func is_alive() -> bool:
	return health > 0


func is_hit_stopped() -> bool:
	return _hit_stop_left > 0.0


func respawn(at: Transform3D) -> void:
	health = max_health
	invulnerable_left = 0.0
	change_state(&"Air")
	wall_normal = Vector3.ZERO
	wall_jump_lock_left = 0.0
	velocity = Vector3.ZERO
	_hit_stop_left = 0.0
	_animation.speed_scale = 1.0
	jump_buffer_left = 0.0
	attack_buffer_left = 0.0
	dash_buffer_left = 0.0
	slide_buffer_left = 0.0
	_set_height(STAND_HEIGHT)
	_switch_queued = false
	global_position = at.origin
	facing_yaw = at.basis.get_euler().y
	_visual.rotation.y = facing_yaw
	reset_physics_interpolation()
	respawned.emit()


## Übernimmt die gekauften Runen.
func apply_progress() -> void:
	max_health = MAX_HEALTH + Progress.bonus(&"life")
	health = max_health
	damage_factor = 1.0 + Progress.bonus(&"blade") / 100.0


func heal(amount: int) -> void:
	if is_alive():
		health = mini(health + amount, max_health)


#region Bewegung

## Eingabe relativ zur Kamera, Länge 0 bis 1.
func move_direction() -> Vector3:
	var input := Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back")
	return Vector3(input.x, 0.0, input.y).rotated(Vector3.UP, camera_rig.yaw)


## Lauftempo samt Schwung.
func run_speed() -> float:
	return stats.run_speed * (1.0 + momentum.amount)


func steer(acceleration: float, friction: float, delta: float) -> void:
	var direction := move_direction()
	var rate := friction if direction.is_zero_approx() else acceleration
	set_horizontal_velocity(
			horizontal_velocity().move_toward(direction * run_speed(), rate * delta))
	if not direction.is_zero_approx():
		var target := atan2(-direction.x, -direction.z)
		facing_yaw = lerp_angle(facing_yaw, target, 1.0 - exp(-stats.turn_speed * delta))


func apply_gravity(delta: float) -> void:
	var gravity := stats.rise_gravity if velocity.y > 0.0 else stats.fall_gravity
	velocity.y = maxf(velocity.y - gravity * delta, -stats.max_fall_speed)


func apply_jump_cut() -> void:
	if not _can_cut_jump:
		return
	if velocity.y <= 0.0:
		_can_cut_jump = false
	elif not Input.is_action_pressed(&"jump"):
		velocity.y *= stats.jump_cut
		_can_cut_jump = false


func horizontal_velocity() -> Vector3:
	return Vector3(velocity.x, 0.0, velocity.z)


func horizontal_speed() -> float:
	return horizontal_velocity().length()


func set_horizontal_velocity(value: Vector3) -> void:
	velocity.x = value.x
	velocity.z = value.z


func facing_direction() -> Vector3:
	return Vector3.FORWARD.rotated(Vector3.UP, facing_yaw)


func face(direction: Vector3) -> void:
	facing_yaw = atan2(-direction.x, -direction.z)

#endregion

#region Aktionen (geben true zurück, wenn der Zustand gewechselt hat)

func try_jump() -> bool:
	if jump_buffer_left <= 0.0:
		return false
	var jump_speed := stats.jump_velocity
	var is_double := coyote_left <= 0.0
	if is_double:
		if air_jumps_left <= 0:
			return false
		air_jumps_left -= 1
		jump_speed = stats.double_jump_velocity
	jump_buffer_left = 0.0
	coyote_left = 0.0
	change_state(&"Air")
	velocity.y = jump_speed
	_can_cut_jump = true
	jumped.emit(is_double)
	return true


func try_dash() -> bool:
	if dash_buffer_left <= 0.0 or dash_cooldown_left > 0.0:
		return false
	if not is_on_floor():
		if air_dashes_left <= 0:
			return false
		air_dashes_left -= 1
	dash_buffer_left = 0.0
	change_state(&"Dash")
	return true


func try_slide() -> bool:
	if slide_buffer_left <= 0.0 or slide_cooldown_left > 0.0 or horizontal_speed() < stats.slide_min_speed:
		return false
	change_state(&"Slide")
	slid.emit()
	return true


func crouch() -> void:
	_set_height(LOW_HEIGHT)


## Ob über der Figur genug Platz zum Aufstehen ist.
func can_stand() -> bool:
	var shape := CapsuleShape3D.new()
	shape.radius = 0.35
	shape.height = STAND_HEIGHT - 0.1
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform.origin = global_position + Vector3.UP * (STAND_HEIGHT * 0.5 + 0.05)
	query.collision_mask = 1
	return get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


func _set_height(height: float) -> void:
	is_low = height < STAND_HEIGHT
	_shape.shape.height = height
	_shape.position.y = height * 0.5


func try_attack() -> bool:
	if attack_buffer_left <= 0.0:
		return false
	change_state(&"Attack")
	return true


func try_wall_run() -> bool:
	var travel := horizontal_velocity()
	var input := move_direction()
	if travel.length() < stats.wall_run_min_speed or input.is_zero_approx():
		return false
	for side: Vector3 in [travel.cross(Vector3.UP).normalized(), travel.cross(Vector3.DOWN).normalized()]:
		var normal := find_wall(side)
		if normal == Vector3.ZERO or normal.dot(wall_normal) > 0.9:
			continue
		# Schräg anlaufen ist gut, frontal dagegen oder davon weg nicht.
		if travel.normalized().dot(normal) < -0.8 or input.dot(normal) > 0.3:
			continue
		wall_normal = normal
		change_state(&"WallRun")
		return true
	return false


## Normale einer senkrechten Wand in dieser Richtung, sonst Vector3.ZERO.
func find_wall(direction: Vector3) -> Vector3:
	var hit := _raycast(Vector3.UP * 1.1, direction * WALL_REACH)
	if hit and absf(hit.normal.y) < 0.1:
		return hit.normal
	return Vector3.ZERO


func wall_jump(along: Vector3) -> void:
	jump_buffer_left = 0.0
	change_state(&"Air")
	velocity = along + wall_normal * stats.wall_jump_push + Vector3.UP * stats.jump_velocity
	wall_jump_lock_left = stats.wall_jump_lock
	momentum.gain()
	_can_cut_jump = true
	jumped.emit(false)


## Ob beim nächsten Schritt mit diesem Tempo noch Boden unter der Figur ist.
func has_ground_ahead(step: Vector3) -> bool:
	return not _raycast(step + step.normalized() * 0.3 + Vector3.UP * 0.5, Vector3.DOWN * 1.2).is_empty()


func has_ground_below(depth: float) -> bool:
	return not _raycast(Vector3.UP * 0.2, Vector3.DOWN * (depth + 0.2)).is_empty()


func begin_level_turn() -> void:
	change_state(&"LevelTurn")

#endregion

#region Kampf

func play_attack(attack: AttackData) -> void:
	_attack = attack
	hitbox.active = false
	chain_open = false
	hitbox.configure(attack.reach, attack.cone_angle)
	_animation.stop()
	_animation.play(attack.animation)
	attack_started.emit(attack)


func stop_attack_animation() -> void:
	hitbox.active = false
	chain_open = false
	_animation.play(&"RESET")


func is_attack_animation_playing() -> bool:
	return _animation.is_playing()


## Richtet den Schlag nach der Eingabe aus und zieht ihn leicht zum Ziel.
func aim_attack() -> void:
	var direction := move_direction()
	if direction.is_zero_approx():
		direction = facing_direction()
	face(direction)

	var best_angle := 0.0
	var best_score := INF
	for target: Node3D in get_tree().get_nodes_in_group(&"lock_on"):
		if not target.is_alive():
			continue
		var offset := target.global_position - global_position
		if absf(offset.y) > 2.5:
			continue
		offset.y = 0.0
		var angle := direction.signed_angle_to(offset, Vector3.UP)
		if offset.length() > LOCK_ON_RANGE or absf(angle) > deg_to_rad(LOCK_ON_CONE):
			continue
		var score := offset.length() + absf(angle) * 2.0
		if score < best_score:
			best_score = score
			best_angle = angle
	var max_turn := deg_to_rad(LOCK_ON_MAX_TURN)
	facing_yaw = wrapf(facing_yaw + clampf(best_angle, -max_turn, max_turn), -PI, PI)


## Im Schlag wartet der Wechsel auf das Kombo-Fenster. Der nächste Schlag der Kombo
## kommt dann schon aus der neuen Waffe.
func _try_switch_weapon() -> void:
	if not _switch_queued or (state.name == &"Attack" and not chain_open):
		return
	_switch_queued = false
	equip(weapons[(weapons.find(weapon) + 1) % weapons.size()])


func equip(next: WeaponData) -> void:
	weapon = next
	weapon_changed.emit(weapon)


## Gibt zurück, ob der Treffer gezählt hat (nicht beim Ausweichen).
func take_hit(damage: int, knockback: Vector3, hit_stop: float) -> bool:
	if is_invulnerable() or not is_alive() or state.name == &"LevelTurn":
		return false
	health = maxi(health - damage, 0)
	invulnerable_left = HURT_PROTECTION
	velocity = knockback
	face(-knockback)
	change_state(&"Hurt")
	_hit_stop_left = hit_stop
	hurt.emit(damage)
	return true


func _on_target_hit(target: Node3D) -> void:
	var push := target.global_position - global_position
	push.y = 0.0
	push = push.normalized() * _attack.knockback + Vector3.UP * _attack.knockback_up
	var was_alive: bool = target.is_alive()
	target.take_hit(roundi(_attack.damage * damage_factor), push, _attack.hit_stop)
	if was_alive and not target.is_alive():
		momentum.gain()
	_hit_stop_left = _attack.hit_stop
	_animation.speed_scale = 0.0
	hit_landed.emit(_attack)

#endregion


func _raycast(offset: Vector3, ray: Vector3) -> Dictionary:
	var from := global_position + offset
	return get_world_3d().direct_space_state.intersect_ray(
			PhysicsRayQueryParameters3D.create(from, from + ray, 1))


func _read_buttons() -> void:
	if Input.is_action_just_pressed(&"jump"):
		jump_buffer_left = stats.jump_buffer
	if Input.is_action_just_pressed(&"attack"):
		attack_buffer_left = ATTACK_BUFFER
	if Input.is_action_just_pressed(&"dash"):
		dash_buffer_left = stats.jump_buffer
	if Input.is_action_just_pressed(&"slide"):
		slide_buffer_left = stats.jump_buffer
	if Input.is_action_just_pressed(&"switch_weapon") and is_alive():
		_switch_queued = true


func _tick_timers(delta: float) -> void:
	coyote_left -= delta
	jump_buffer_left -= delta
	attack_buffer_left -= delta
	dash_buffer_left -= delta
	dash_cooldown_left -= delta
	invulnerable_left -= delta
	wall_jump_lock_left -= delta
	slide_buffer_left -= delta
	slide_cooldown_left -= delta
