extends PlayerState
## Läuft an einer Wand entlang. Sprung stößt ab, Dash bricht ab.

const STICK_SPEED := 2.0

var _along := Vector3.FORWARD
var _speed := 0.0
var _time_left := 0.0


func enter() -> void:
	_time_left = player.stats.wall_run_duration
	_along = player.horizontal_velocity().slide(player.wall_normal).normalized()
	_speed = maxf(player.horizontal_speed(), player.stats.run_speed)
	player.wall_side = 1 if _along.cross(Vector3.UP).dot(player.wall_normal) < 0.0 else -1
	player.velocity.y = clampf(player.velocity.y, 0.0, player.stats.wall_run_lift)
	player.air_jumps_left = player.stats.air_jumps
	player.air_dashes_left = player.stats.air_dashes
	player.face(_along)


func exit() -> void:
	player.wall_side = 0


func tick(delta: float) -> void:
	_time_left -= delta
	player.set_horizontal_velocity(_along * _speed - player.wall_normal * STICK_SPEED)
	player.velocity.y -= player.stats.wall_run_gravity * delta

	if player.jump_buffer_left > 0.0:
		player.wall_jump(_along * _speed)
		return
	if player.try_dash():
		return
	if player.is_on_floor():
		player.change_state(&"Ground")
	elif _time_left <= 0.0 or player.move_direction().dot(_along) < 0.3 \
			or player.find_wall(-player.wall_normal) == Vector3.ZERO \
			or player.get_real_velocity().dot(_along) < _speed * 0.3 and _time_left < player.stats.wall_run_duration - 0.1:
		player.set_horizontal_velocity(_along * _speed)
		# Kurz nach dem Wandende zählt ein Sprung noch als erster Sprung.
		player.coyote_left = player.stats.coyote_time
		player.change_state(&"Air")
