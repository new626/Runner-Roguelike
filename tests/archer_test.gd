extends RefCounted
## Bogenschütze in levels/ritter_arena.tscn: Pfeil trifft, geht im Dash durch, fliegt über eine rutschende
## Figur und lässt sich zurückschlagen. Wird von run_tests.gd aufgerufen.

var _tests: SceneTree
var _player: Player
var _archer: MeleeEnemy


func run(tests: SceneTree) -> void:
	_tests = tests
	var arena: Node3D = load("res://levels/ritter_arena.tscn").instantiate()
	arena.get_node("Ebene1/Ritter").free()
	_archer = load("res://enemies/archer/archer.tscn").instantiate()
	arena.get_node("Ebene1").add_child(_archer)
	_archer.position = Vector3(0, 0, -7)
	_archer.rotation.y = PI
	tests.root.add_child(arena)
	_player = arena.player

	var arrow := await _next_arrow()
	tests._check("Bogenschütze steht sichtbar und schießt", arrow != null and _archer._model.visible)
	var flight := 0
	while is_instance_valid(arrow) and flight < 180:
		flight += 1
		await tests.physics_frame
	tests._check("Langsamer Pfeil trifft die Figur (%.2f s Flug)" % (flight / 60.0),
			_player.health == Player.MAX_HEALTH - 10 and flight > 40)

	arrow = await _next_arrow()
	_player.invulnerable_left = 3.0
	while is_instance_valid(arrow) and arrow.global_position.z < 7.0:
		await tests.physics_frame
	tests._check("Unverwundbar geht er hindurch", is_instance_valid(arrow) and _player.health == Player.MAX_HEALTH)

	arrow = await _next_arrow()
	await _until_close(arrow, 4.0)
	Input.action_press("move_forward")
	Input.action_press("slide")
	while is_instance_valid(arrow) and arrow.global_position.z < _player.global_position.z + 1.0:
		await tests.physics_frame
	tests._check("Rutschen geht darunter durch", is_instance_valid(arrow) and _player.health == Player.MAX_HEALTH)
	Input.action_release("move_forward")
	Input.action_release("slide")

	arrow = await _next_arrow()
	await _until_close(arrow, 3.6)
	Input.action_press("attack")
	for i in 60:
		await tests.physics_frame
	Input.action_release("attack")
	tests._check("Ein Hieb schlägt ihn zurück und zerstört den Schützen", not _archer.is_alive() and _player.health == Player.MAX_HEALTH)
	arena.queue_free()
	await tests.physics_frame


## Figur zurück an den Anfang, dann auf den nächsten Pfeil warten.
func _next_arrow() -> Arrow:
	_player.respawn(Transform3D(Basis.IDENTITY, Vector3(0, 0, 4)))
	await _tests.physics_frame
	for i in 480:
		for node: Node in _archer.get_parent().get_children():
			if node is Arrow and not node.is_queued_for_deletion():
				return node
		await _tests.physics_frame
	return null


func _until_close(arrow: Arrow, distance: float) -> void:
	while is_instance_valid(arrow) and arrow.global_position.distance_to(_player.global_position) > distance:
		await _tests.physics_frame
