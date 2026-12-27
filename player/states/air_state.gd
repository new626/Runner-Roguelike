extends PlayerState
## Sprung, Doppelsprung und Fall.


func tick(delta: float) -> void:
	player.apply_gravity(delta)
	player.apply_jump_cut()
	var control := player.stats.air_acceleration * (0.15 if player.wall_jump_lock_left > 0.0 else 1.0)
	player.steer(control, control * 0.5, delta)
	if player.try_dash() or player.try_jump() or player.try_attack() or player.try_wall_run():
		return
	if player.is_on_floor() and player.velocity.y <= 0.0:
		player.change_state(&"Ground")
