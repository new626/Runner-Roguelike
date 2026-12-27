class_name MeleeEnemy
extends CharacterBody3D
## Gegner: schläft oder steht Wache, erwacht, verfolgt die Figur, kündigt Angriffe an, wankt und stirbt.
## Blick ist -Z. Beim Neustart der Figur steht er wieder am Anfang.

signal died

enum State { SLEEP, RISE, CHASE, WINDUP, STRIKE, STAGGER, DEAD }

const GRAVITY := 38.0
const FRICTION := 24.0
## Der Vorstoß ist sofort auf Tempo und steht sofort, sonst stimmt der Warnfächer nicht.
const LUNGE_GRIP := 400.0
const FLASH_TIME := 0.10
const AIM_TURN := 2.0
## Pause zwischen dem Treffer und dem nächsten Ausholen einer Folge.
const COMBO_GAP := 0.1
## So lange erlischt er, und so lange bleibt die Kamera bei ihm.
const DEATH_TIME := 1.8

@export var stats: EnemyStats

var health := 0
var state := State.SLEEP

var _home: Transform3D
var _player: Player
var _attack: EnemyAttack
var _time := 0.0
var _pause := 0.0
var _windup := 0.0
var _combo_left := 0
var _shot := false
var _hit_stop := 0.0
var _flash := 0.0
var _poise_damage := 0.0

@onready var _model: EnemyModel = $Model
@onready var _hitbox: ConeHitbox = $ConeHitbox
@onready var _warning: AttackWarning = $AttackWarning
@onready var _bar: MeshInstance3D = $HealthBar
@onready var _shape: CollisionShape3D = $Shape
@onready var _trail: BladeTrail = $BladeTrail


func _ready() -> void:
	_home = global_transform
	_hitbox.show_debug = false
	_hitbox.target_hit.connect(_on_target_hit)
	_trail.follow(_model)
	reset()


func is_alive() -> bool:
	return health > 0 and not _is_buried()


func reset() -> void:
	global_transform = _home
	velocity = Vector3.ZERO
	health = stats.max_health
	_poise_damage = 0.0
	_hit_stop = 0.0
	_flash = 0.0
	_pause = 0.0
	_model.set_boost(1.0)
	_model.set_flash(0.0)
	_enter(State.SLEEP)
	reset_physics_interpolation()


func take_hit(damage: int, knockback: Vector3, hit_stop: float) -> void:
	if not is_alive():
		return
	health = maxi(health - damage, 0)
	_hit_stop = hit_stop
	_flash = FLASH_TIME
	_model.set_flash(1.0)
	_bar.visible = health > 0
	(_bar.material_override as ShaderMaterial).set_shader_parameter("fill", float(health) / stats.max_health)
	if health == 0:
		velocity = knockback
		_enter(State.DEAD)
		died.emit()
		return
	# Im Wanken zählt nichts, sonst ließe er sich endlos festhalten.
	if state != State.STAGGER:
		_poise_damage += damage
	if _poise_damage >= stats.poise:
		_poise_damage = 0.0
		velocity = knockback
		_enter(State.STAGGER)
	elif state == State.CHASE:
		velocity = knockback * 0.35


func _physics_process(delta: float) -> void:
	if not _find_player():
		return
	if _flash > 0.0:
		_flash -= delta
		if _flash <= 0.0:
			_model.set_flash(0.0)
	_hit_stop -= delta
	_model.player.speed_scale = 0.0 if _hit_stop > 0.0 or _is_holding() else 1.0
	if _hit_stop > 0.0:
		return
	_time += delta
	_poise_damage = maxf(_poise_damage - stats.poise_recovery * delta, 0.0)
	match state:
		State.SLEEP:
			if _to_player().length() < stats.wake_distance and absf(_player.global_position.y - global_position.y) < 3.0:
				_enter(State.RISE if stats.buried else State.CHASE)
			return
		State.RISE:
			if _time * stats.rise_speed >= _model.player.get_animation(&"rise").length:
				_enter(State.CHASE)
			return
		State.CHASE:
			_chase(delta)
		State.WINDUP:
			_wind_up(delta)
		State.STRIKE:
			_strike(delta)
		State.STAGGER:
			_slide(Vector3.ZERO, delta)
			if _time >= stats.stagger_time:
				_enter(State.CHASE)
		State.DEAD:
			_slide(Vector3.ZERO, delta)
			_model.set_boost(maxf(1.0 - _time / DEATH_TIME, 0.0))
			if _time >= DEATH_TIME:
				remove_from_group(&"fighting")
	velocity.y -= GRAVITY * delta
	move_and_slide()


func _enter(next: State) -> void:
	state = next
	_time = 0.0
	_hitbox.active = false
	_trail.emitting = false
	_warning.hide()
	_model.visible = next != State.SLEEP or not stats.buried
	_shape.set_deferred("disabled", _is_buried())
	# Tot steht er der Figur nicht im Weg, braucht aber weiter den Boden.
	set_collision_layer_value(3, next != State.DEAD)
	set_collision_mask_value(2, next != State.DEAD)
	if next != State.DEAD:
		_model.set_boost(1.0)
	if next in [State.SLEEP, State.RISE] or not stats.draws_camera:
		remove_from_group(&"fighting")
	else:
		add_to_group(&"fighting") # die Kamera hält ihn im Bild
	match next:
		State.SLEEP:
			_bar.hide()
			_model.restart(&"rise" if stats.buried else &"idle", 0.0)
			if stats.buried:
				_model.player.pause()
			else:
				_model.player.seek(randf() * 1.5) # Wachen atmen nicht im Gleichtakt
		State.RISE:
			_model.restart(&"rise", 0.0, stats.rise_speed)
		State.CHASE:
			_pause = randf_range(stats.pause_min, stats.pause_max)
		State.WINDUP:
			_shot = false
			_model.restart(_attack.clip, 0.15, 1.0, _attack.clip_start)
			_hitbox.configure(_attack.reach, _attack.cone_angle)
			_warning.begin(_reach_with_lunge(), _attack.cone_angle)
		State.STAGGER:
			_model.restart(&"hit", 0.05, 0.5)
		State.DEAD:
			_model.die(velocity)


func _chase(delta: float) -> void:
	var offset := _to_player()
	var distance := offset.length()
	_turn_to(offset, delta)
	_pause -= delta
	if distance > stats.leash_distance or not _player.is_alive():
		_slide(Vector3.ZERO, delta)
		_model.play(&"idle", 0.25)
		return
	if _pause <= 0.0 and absf(_player.global_position.y - global_position.y) < 2.0:
		if _choose_attack():
			_combo_left = randi_range(1, stats.combo_max) - 1
			_windup = _attack.windup
			_enter(State.WINDUP)
			return
	var speed := stats.run_speed if distance > stats.run_distance else stats.walk_speed
	if distance < stats.keep_distance:
		speed = 0.0
	_slide(_facing() * speed, delta)
	if horizontal_speed() < 0.4:
		_model.play(&"idle", 0.25)
	elif speed > stats.walk_speed:
		_model.play(&"run", 0.2, 1.25)
	else:
		_model.play(&"walk", 0.25, 1.3)


func _choose_attack() -> bool:
	var distance := _to_player().length()
	var options := stats.attacks.filter(func(attack: EnemyAttack) -> bool:
		return distance >= attack.min_distance and distance <= attack.max_distance)
	if options.is_empty():
		return false
	_attack = options.pick_random()
	return true


func _wind_up(delta: float) -> void:
	var done := _time / _windup
	if _time < _windup - stats.aim_lock:
		_turn_to(_to_player(), delta * AIM_TURN)
	else:
		_warning.lock()
	_slide(Vector3.ZERO, delta)
	_warning.set_fill(minf(done, 1.0))
	_model.set_boost(1.0 + 1.6 * done)
	if done >= 1.0:
		state = State.STRIKE
		_time = 0.0


func _strike(delta: float) -> void:
	var clip := _attack.hold_at + _time
	if _attack.projectile:
		if clip >= _attack.active_from and not _shot:
			_shot = true
			_warning.hide()
			Arrow.shoot(_attack, self, _model.blade.global_position, _player)
	else:
		_hitbox.active = clip >= _attack.active_from and clip <= _attack.active_to
		_trail.emitting = clip <= _attack.active_to + 0.05
	_slide(_facing() * _attack.lunge_speed if clip <= _attack.active_to else Vector3.ZERO, delta, LUNGE_GRIP)
	if clip > _attack.active_to or _attack.lunge_speed > 0.0: # sonst wandert der Fächer mit
		_warning.hide()
	if clip > _attack.active_to:
		_model.set_boost(1.0)
	if _combo_left > 0 and clip >= _attack.active_to + COMBO_GAP and _player.is_alive() and _choose_attack():
		_combo_left -= 1
		_windup = stats.combo_windup
		_enter(State.WINDUP)
	elif clip >= _attack.clip_end:
		_enter(State.CHASE)


func _is_buried() -> bool:
	return stats.buried and state in [State.SLEEP, State.RISE]


## In der Ankündigung bleibt die Ausholbewegung an ihrem höchsten Punkt stehen.
func _is_holding() -> bool:
	return state == State.WINDUP and _attack.clip_start + _time >= _attack.hold_at


## Der Fächer zeigt auch den Weg, den er beim Zuschlagen nach vorn macht.
func _reach_with_lunge() -> float:
	return _attack.reach + _attack.lunge_speed * (_attack.active_to - _attack.hold_at)


func _to_player() -> Vector3:
	var offset := _player.global_position - global_position
	offset.y = 0.0
	return offset


func _facing() -> Vector3:
	return -global_basis.z


func horizontal_speed() -> float:
	return Vector2(velocity.x, velocity.z).length()


func _turn_to(direction: Vector3, delta: float) -> void:
	if direction.length() > 0.1:
		global_rotation.y = lerp_angle(global_rotation.y, atan2(-direction.x, -direction.z), 1.0 - exp(-stats.turn_speed * delta))


## Horizontales Tempo ändern, nie über eine Kante.
func _slide(goal: Vector3, delta: float, grip := FRICTION) -> void:
	var flat := Vector3(velocity.x, 0.0, velocity.z).move_toward(goal, grip * delta)
	if is_on_floor() and flat.length() > 0.1:
		var from := global_position + flat.normalized() * 0.7 + Vector3.UP * 0.5
		var query := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 1.5, 1)
		if get_world_3d().direct_space_state.intersect_ray(query).is_empty():
			flat = Vector3.ZERO
	velocity.x = flat.x
	velocity.z = flat.z


func _find_player() -> bool:
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group(&"player")
		if _player:
			_player.respawned.connect(reset)
	return _player != null


func _on_target_hit(target: Node3D) -> void:
	var push := _facing() * _attack.knockback + Vector3.UP * 3.0
	if target.take_hit(_attack.damage, push, _attack.hit_stop):
		_hit_stop = _attack.hit_stop
