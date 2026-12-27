extends PlayerState
## Getroffen: kurz ohne Kontrolle, bei null Leben die Sterbebewegung.

const HURT_TIME := 0.32
const DEATH_TIME := 1.9
const BRAKE := 22.0

var _time_left := 0.0


func enter() -> void:
	_time_left = HURT_TIME if player.is_alive() else DEATH_TIME


func tick(delta: float) -> void:
	player.apply_gravity(delta)
	player.set_horizontal_velocity(player.horizontal_velocity().move_toward(Vector3.ZERO, BRAKE * delta))
	_time_left -= delta
	if _time_left > 0.0:
		return
	if player.is_alive():
		player.change_state(player.free_state())
	else:
		player.died.emit()
