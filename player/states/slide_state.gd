extends PlayerState
## Rutschen mit flacher Kollision. Unter einer niedrigen Decke bleibt die Figur
## unten und kriecht in Eingaberichtung weiter, bis sie wieder aufstehen kann.

## Wie stark sich ein laufender Rutscher noch lenken lässt.
const TURN_RATE := 1.8

var _direction := Vector3.FORWARD
var _speed := 0.0
var _time_left := 0.0
var _went_under := false


func enter() -> void:
	player.slide_buffer_left = 0.0
	_direction = player.facing_direction()
	# Schon geduckt heißt: unter einer Decke getroffen worden, also nur weiterkriechen.
	_time_left = 0.0 if player.is_low else player.stats.slide_duration
	_speed = 0.0 if player.is_low else maxf(
			player.horizontal_speed(), player.stats.slide_speed * (1.0 + player.momentum.amount))
	_went_under = false
	player.crouch()


func exit() -> void:
	player.slide_cooldown_left = player.stats.slide_cooldown


func tick(delta: float) -> void:
	_time_left -= delta
	player.apply_gravity(delta)
	_speed = maxf(_speed - player.stats.slide_friction * delta, player.stats.crawl_speed)
	var input := player.move_direction()
	if _time_left <= 0.0 and not input.is_zero_approx():
		_direction = input.normalized()
	elif not input.is_zero_approx():
		_direction = _direction.move_toward(input.normalized(), TURN_RATE * delta).normalized()
	player.face(_direction)
	player.set_horizontal_velocity(_direction * _speed)
	if _went_under and player.can_stand():
		_went_under = false
		player.momentum.gain()

	if not player.is_on_floor():
		player.change_state(&"Air")
	elif not player.can_stand():
		_went_under = true
		return
	elif player.try_dash() or player.try_jump() or player.try_attack():
		return
	elif _time_left <= 0.0:
		player.change_state(&"Ground")
