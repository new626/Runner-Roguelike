extends PlayerState


func tick(delta: float) -> void:
	if player.is_low:
		player.change_state(&"Slide")
		return
	player.apply_gravity(delta)
	player.steer(player.stats.ground_acceleration, player.stats.ground_friction, delta)
	if player.try_dash() or player.try_jump() or player.try_slide() or player.try_attack():
		return
	if not player.is_on_floor():
		player.change_state(&"Air")
