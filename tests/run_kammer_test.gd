extends SceneTree
## Aufwachen, Runen kaufen, Waffe wählen, durchs Tor in die Burg, sterben und wieder in der Kammer aufwachen.
## godot --headless --fixed-fps 60 --path . --script tests/run_kammer_test.gd

const KAMMER := "res://levels/kammer/kammer.tscn"
const BURG := "res://levels/burg/burg.tscn"
const SAVE := "user://test_kammer.json"

var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	Progress.path = SAVE
	_test_save_file()
	change_scene_to_file(KAMMER)
	await _arrive(KAMMER)
	await _ticks(5)
	var player: Player = current_scene.player
	Input.action_press("move_forward")
	var bones: Skeleton3D = player.get_node("Visual/Model/Hero").skeleton
	var head := bones.get_bone_global_pose(bones.find_bone("J_Bip_C_Head")).origin.y
	_check("Veyra wacht liegend auf (Kopf %.2f m)" % head, player.state.name == &"Wake" and head < 0.6)
	await _ticks(60)
	_check("Beim Aufstehen läuft sie nicht los", player.horizontal_speed() < 0.1)
	head = bones.get_bone_global_pose(bones.find_bone("J_Bip_C_Head")).origin.y
	_check("Sie richtet sich dabei auf (Kopf %.2f m)" % head, player.state.name == &"Wake" and head > 0.9)
	Input.action_release("move_forward")
	await _ticks(80)
	_check("Danach ist sie frei", player.state.name == &"Ground")

	Progress.shards = 7
	await _use(player, Vector3(-4.8, 0, -4.8))
	_check("Rune des Lebens gekauft", Progress.levels[&"life"] == 1 and Progress.shards == 2 and player.health == 120)
	await _use(player, Vector3(-4.8, 0, -4.8))
	_check("Zu wenig Splitter kaufen nichts", Progress.levels[&"life"] == 1 and Progress.shards == 2)
	Progress.shards = 5
	await _use(player, Vector3(-7.0, 0, 0))
	_check("Rune der Klinge gekauft", is_equal_approx(player.damage_factor, 1.15))
	var taken: Array[WeaponData] = []
	for z: float in [-2.4, 0.0, 2.4]:
		await _use(player, Vector3(7.6, 0, z))
		if player.weapon not in taken:
			taken.append(player.weapon)
	_check("Alle drei Waffen lassen sich nehmen", taken.size() == 3)
	player.equip(player.weapons[1])

	player.respawn(Transform3D(Basis.IDENTITY, Vector3(0, 0, -6)))
	Input.action_press("move_forward")
	_check("Das Tor führt in die Burg", await _arrive(BURG))
	Input.action_release("move_forward")
	await _ticks(5)
	player = current_scene.player
	_check("Runen und Waffe kommen mit", player.health == 120 and player.weapon == player.weapons[1])

	var skeleton: MeleeEnemy = current_scene.get_node("Ebene1/Skelett7/Skelett")
	Progress.levels[&"harvest"] = 1
	for i in 2:
		player.health = 50
		skeleton.state = MeleeEnemy.State.CHASE
		skeleton.health = 1
		skeleton.take_hit(10, Vector3.ZERO, 0.0)
		_check("Skelett heilt beim Sieg", player.health == 54)
	_check("Splitter gibt es nur einmal je Lauf", Progress.shards == 1)
	player.invulnerable_left = 0.0
	player.take_hit(999, Vector3.BACK, 0.0)
	_check("Der Tod führt in die Kammer", await _arrive(KAMMER))
	await _ticks(5)
	_check("Dort wacht sie wieder auf, Splitter bleiben",
			current_scene.player.state.name == &"Wake" and current_scene.player.health == 120 and Progress.shards == 1)

	change_scene_to_file(BURG)
	await _arrive(BURG)
	await _ticks(5)
	current_scene.player.respawn(Transform3D(Basis.IDENTITY, Vector3(0, 0, -134)))
	Input.action_press("move_forward")
	_check("Das Ziel der Burg führt in die Kammer", await _arrive(KAMMER))
	Input.action_release("move_forward")
	DirAccess.remove_absolute(SAVE)
	print("%d Fehler" % failures if failures else "Alle Tests bestanden")
	quit(1 if failures else 0)


func _test_save_file() -> void:
	for broken: String in ["kaputt{", "[1]", '{"shards": "x", "runes": 3}', '{"shards": -4, "runes": {"life": 99}}']:
		var file := FileAccess.open(SAVE, FileAccess.WRITE)
		file.store_string(broken)
		file.close()
		Progress.load_file()
		_check("Kaputter Spielstand wird verkraftet: " + broken, Progress.shards == 0 and Progress.levels[&"life"] in [0, 3])
	DirAccess.remove_absolute(SAVE)
	Progress.load_file()
	Progress.add_shards(5)
	Progress.buy(&"harvest")
	Progress.add_shards(3)
	Progress.shards = 0
	Progress.levels.clear()
	Progress.load_file()
	_check("Spielstand bleibt erhalten", Progress.shards == 3 and Progress.levels[&"harvest"] == 1)
	DirAccess.remove_absolute(SAVE)
	Progress.load_file()


## Stellt die Figur vor eine Stelle und drückt die Taste.
func _use(player: Player, at: Vector3) -> void:
	player.respawn(Transform3D(Basis.IDENTITY, at))
	await _ticks(8)
	for pressed: bool in [true, false]:
		var event := InputEventAction.new()
		event.action = &"interact"
		event.pressed = pressed
		Input.parse_input_event(event)
		await _ticks(2)


func _arrive(scene: String) -> bool:
	for i in 60 * 8:
		if current_scene and current_scene.scene_file_path == scene and current_scene.is_node_ready():
			return true
		await physics_frame
	return false


func _ticks(count: int) -> void:
	for i in count:
		await physics_frame


func _check(label: String, passed: bool) -> void:
	print(("ok      " if passed else "FEHLER  ") + label)
	if not passed:
		failures += 1
