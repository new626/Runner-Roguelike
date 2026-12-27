extends RefCounted
## Skelette in levels/ritter_arena.tscn: wenige Treffer, Zerfall, Rückkehr. Wird von run_tests.gd aufgerufen.

const KATANA := preload("res://combat/attacks/slash_1.tres")
const SCYTHE := preload("res://combat/attacks/scythe_1.tres")


func run(tests: SceneTree) -> void:
	var arena: Node3D = load("res://levels/ritter_arena.tscn").instantiate()
	arena.get_node("Ebene1/Ritter").free()
	var skeleton: MeleeEnemy = load("res://enemies/skeleton/skeleton.tscn").instantiate()
	arena.get_node("Ebene1").add_child(skeleton)
	tests.root.add_child(arena)
	var player: Player = arena.player
	player.respawn(Transform3D(Basis.IDENTITY, Vector3(0, 0, 4)))
	await _wait(tests, func() -> bool: return player.health < Player.MAX_HEALTH, 10.0)
	_check(tests, "Skelett greift an", player.health == Player.MAX_HEALTH - 10)
	_check(tests, "Skelett zieht die Kamera nicht auf sich", not skeleton.is_in_group("fighting"))

	skeleton.take_hit(KATANA.damage, Vector3.FORWARD, 0.0)
	_check(tests, "Ein Katana-Hieb unterbricht es", skeleton.state == MeleeEnemy.State.STAGGER)
	skeleton.take_hit(KATANA.damage, Vector3.FORWARD * 6.0, 0.0)
	_check(tests, "Der zweite zerstört es", not skeleton.is_alive())
	var bones: Skeleton3D = skeleton._model.skeleton
	await _wait(tests, func() -> bool: return false, 3.0)
	var highest := 0.0
	for bone: String in BoneCollapse.PIECES:
		highest = maxf(highest, bones.get_bone_global_pose(bones.find_bone("J_Bip_" + bone)).origin.y)
	_check(tests, "Seine Knochen liegen am Boden (%.2f m)" % highest, highest < 0.2 and absf(skeleton.global_position.y) < 0.1)

	player.respawn(Transform3D(Basis.IDENTITY, Vector3(0, 0, 4)))
	await _wait(tests, skeleton.is_alive, 6.0)
	await _wait(tests, func() -> bool: return false, 0.3)
	var head := bones.get_bone_global_pose(bones.find_bone("J_Bip_C_Head")).origin.y
	_check(tests, "Nach dem Neustart steht es wieder (%.2f m)" % head, skeleton.is_alive() and head > 1.0)
	skeleton.take_hit(SCYTHE.damage, Vector3.FORWARD, 0.0)
	_check(tests, "Die Sense zerstört es mit einem Hieb", not skeleton.is_alive())
	arena.queue_free()
	await tests.physics_frame


func _wait(tests: SceneTree, condition: Callable, limit: float) -> void:
	for i in int(limit * 60.0):
		if condition.call():
			return
		await tests.physics_frame


func _check(tests: SceneTree, text: String, passed: bool) -> void:
	tests._check(text, passed)
