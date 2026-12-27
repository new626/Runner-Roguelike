extends RefCounted
## Kampf gegen den Ritter in levels/ritter_arena.tscn. Wird von run_tests.gd aufgerufen.

var _tests: SceneTree
var _arena: Node3D
var _player: Player
var _knight: MeleeEnemy


func run(tests: SceneTree) -> void:
	_tests = tests
	_arena = load("res://levels/ritter_arena.tscn").instantiate()
	tests.root.add_child(_arena)
	_player = _arena.player
	_knight = _arena.get_node("Ebene1/Ritter")
	await _ticks(30)
	_check("Ritter schläft, solange die Figur weit weg ist", _knight.state == MeleeEnemy.State.SLEEP and not _knight.is_alive())

	_player.respawn(Transform3D(Basis.IDENTITY, Vector3(0, 0, 4)))
	_knight.reset()
	var warned := await _wait(func() -> bool: return _knight.state == MeleeEnemy.State.WINDUP, 8.0)
	_check("Ritter steht auf und holt aus", warned >= 0.0 and _player.health == Player.MAX_HEALTH)
	var delay := await _wait(func() -> bool: return _player.health < Player.MAX_HEALTH, 6.0)
	_check("Treffer kommt erst nach der Ankündigung (%.2f s)" % delay, delay >= 0.7)

	_knight._combo_left = 1
	await _wait(func() -> bool: return _knight.state == MeleeEnemy.State.WINDUP, 1.0)
	_check("Folgeschlag kommt sofort und wieder mit Ankündigung", _knight.state == MeleeEnemy.State.WINDUP
			and _knight._windup == _knight.stats.combo_windup and _knight._warning.visible)

	_knight.reset()
	await _wait(func() -> bool: return _knight.state == MeleeEnemy.State.CHASE, 8.0)
	var circling := 0
	while _knight.state == MeleeEnemy.State.CHASE and circling < 180:
		circling += 1
		_player.global_position = _knight.global_position + Vector3.FORWARD.rotated(Vector3.UP, circling * 0.09) * 2.0
		await _ticks(1)
	_check("Wer ihn eng umkreist, wird trotzdem angegriffen", _knight.state == MeleeEnemy.State.WINDUP)

	var before := _player.health
	_player.invulnerable_left = 1.0
	_check("Ausweichen schützt", not _player.take_hit(20, Vector3.BACK, 0.0) and _player.health == before)

	_knight.take_hit(_knight.stats.poise, Vector3.FORWARD, 0.0)
	_check("Schwere Treffer bringen ihn ins Wanken", _knight.state == MeleeEnemy.State.STAGGER)
	_knight.take_hit(999, Vector3.FORWARD, 0.0)
	_check("Ritter stirbt", _knight.state == MeleeEnemy.State.DEAD and not _knight.is_alive())
	await _ticks(60)
	_check("Toter Ritter bleibt auf dem Boden liegen", absf(_knight.global_position.y) < 0.1)

	_player.invulnerable_left = 0.0
	_player.take_hit(999, Vector3.BACK, 0.0)
	_check("Figur stirbt", not _player.is_alive())
	var restarted := await _wait(func() -> bool: return _player.is_alive(), 4.0)
	_check("Danach startet der Kampf von vorn", restarted > 1.0 and _knight.health == _knight.stats.max_health
			and _knight.state == MeleeEnemy.State.SLEEP and _player.health == Player.MAX_HEALTH)
	_arena.queue_free()
	await _ticks(2)


## Sekunden, bis die Bedingung stimmt, oder -1.
func _wait(condition: Callable, limit: float) -> float:
	for i in int(limit * 60.0):
		if condition.call():
			return i / 60.0
		await _tests.physics_frame
	return -1.0


func _ticks(count: int) -> void:
	for i in count:
		await _tests.physics_frame


func _check(label: String, passed: bool) -> void:
	_tests._check(label, passed)
