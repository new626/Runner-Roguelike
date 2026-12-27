extends PlayerState
## Kombo. Dash und Sprung brechen jederzeit ab. Der nächste Schlag startet,
## sobald die Animation das Kombo-Fenster öffnet (player.chain_open).

const AIR_GRAVITY_SCALE := 0.45
const BRAKE := 70.0

var step := 0
var attack: AttackData


func enter() -> void:
	step = 0
	_start_step()


func exit() -> void:
	player.stop_attack_animation()


func tick(delta: float) -> void:
	player.apply_gravity(delta * (1.0 if player.is_on_floor() else AIR_GRAVITY_SCALE))
	var advance := attack.advance_speed
	if not player.is_on_floor():
		advance = minf(advance, player.horizontal_speed())
	var target := player.facing_direction() * advance
	var next := player.horizontal_velocity().move_toward(target, BRAKE * delta)
	# Schläge tragen nie über eine Kante. Sprung und Dash bleiben möglich.
	if player.is_on_floor() and not player.has_ground_ahead(next * delta):
		next = Vector3.ZERO
	player.set_horizontal_velocity(next)

	if player.try_dash() or player.try_jump():
		return
	if player.chain_open and player.attack_buffer_left > 0.0 and step + 1 < player.weapon.combo.size():
		step += 1
		_start_step()
	elif not player.is_attack_animation_playing():
		player.change_state(player.free_state())


func _start_step() -> void:
	player.attack_buffer_left = 0.0
	player.aim_attack()
	attack = player.weapon.combo[step]
	player.play_attack(attack)
