extends PlayerState
## Kombo. Dash und Sprung brechen jederzeit ab. Der nächste Schlag startet,
## sobald die Animation das Kombo-Fenster öffnet (player.chain_open).

const AIR_GRAVITY_SCALE := 0.45
const BRAKE := 70.0

var step := 0


func enter() -> void:
	step = 0
	_start_step()


func exit() -> void:
	player.stop_attack_animation()


func tick(delta: float) -> void:
	player.apply_gravity(delta * (1.0 if player.is_on_floor() else AIR_GRAVITY_SCALE))
	var attack: AttackData = player.combo[step]
	var target := player.facing_direction() * attack.advance_speed
	player.set_horizontal_velocity(player.horizontal_velocity().move_toward(target, BRAKE * delta))

	if player.try_dash() or player.try_jump():
		return
	if player.chain_open and player.attack_buffer_left > 0.0 and step + 1 < player.combo.size():
		step += 1
		_start_step()
	elif not player.is_attack_animation_playing():
		player.change_state(player.free_state())


func _start_step() -> void:
	player.attack_buffer_left = 0.0
	player.aim_attack()
	player.play_attack(player.combo[step])
