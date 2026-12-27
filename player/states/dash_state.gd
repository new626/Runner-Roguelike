extends PlayerState

var _time_left := 0.0
var _direction := Vector3.FORWARD


func enter() -> void:
	_time_left = player.stats.dash_duration
	_direction = player.move_direction()
	if _direction.is_zero_approx():
		_direction = player.facing_direction()
	_direction = _direction.normalized()
	player.face(_direction)
	player.invulnerable_left = player.stats.dash_invulnerability


func exit() -> void:
	# Kein Überschuss-Tempo mitnehmen, sonst wird jeder Dash zum Weitsprung.
	var speed := minf(player.horizontal_speed(), player.stats.run_speed)
	player.set_horizontal_velocity(_direction * speed)
	player.dash_cooldown_left = player.stats.dash_cooldown


func tick(delta: float) -> void:
	player.velocity = _direction * player.stats.dash_speed
	if player.try_jump():
		return
	_time_left -= delta
	if _time_left <= 0.0:
		player.change_state(player.free_state())
