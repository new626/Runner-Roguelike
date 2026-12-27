extends PlayerState
## Sprung, Doppelsprung und Fall.


func tick(delta: float) -> void:
	player.apply_gravity(delta)
	player.apply_jump_cut()
	player.steer(player.stats.air_acceleration, player.stats.air_acceleration * 0.5, delta)
	if player.try_dash() or player.try_jump() or player.try_attack():
		return
	if player.is_on_floor() and player.velocity.y <= 0.0:
		player.change_state(&"Ground")
