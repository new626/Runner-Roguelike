extends PlayerState
## Aufwachen in der Startkammer: Die Figur steht vom Boden auf, so lange ohne Kontrolle.

const WAKE_TIME := 2.0

var _time_left := 0.0


func enter() -> void:
	_time_left = WAKE_TIME
	player.woke.emit(WAKE_TIME)


func tick(delta: float) -> void:
	player.apply_gravity(delta)
	_time_left -= delta
	if _time_left <= 0.0:
		player.change_state(player.free_state())
