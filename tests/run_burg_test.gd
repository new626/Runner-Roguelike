extends SceneTree
## Ein Bot läuft die Burg über echte Eingaben vom Start bis zum Ziel.
## godot --headless --fixed-fps 60 --path . --script tests/run_burg_test.gd
## Mit "-- schwung" am Ende läuft er dauernd mit vollem Schwung.

const WALL_START := -34.0

var player: Player
var wall_done := false
var knight_ok := false
var bend_ok := false


func _initialize() -> void:
	_run.call_deferred()


## Nah bei der Figur ist nichts gebogen, in der Ferne steigt die Welt oder fällt ab, ohne Sprung am Übergang.
func _check_bend(bend: WorldBend) -> void:
	var at := player.global_position
	for i in 5:
		await process_frame
	var near := at + Vector3(0, 2, -bend.start + 0.1)
	var edge := at + Vector3(0, 2, -bend.start - 0.1)
	var far := at + Vector3(0, 0, -100)
	var passed := bend.bend_point(near) == near and bend.bend_point(edge).distance_to(edge) < 0.05 \
			and bend.bend_point(far).y > at.y + 10.0
	bend.next_mode()
	for i in 90:
		await process_frame
	bend_ok = passed and bend.bend_point(far).y < at.y - 10.0
	print("%s Welt biegt sich hoch und runter" % ("ok" if bend_ok else "FEHLER"))


## Der Ritter im Hof besiegt eine stehende Figur, danach steht sie am Hof-Rücksetzpunkt und er schläft wieder.
func _check_knight(main: Node3D) -> void:
	var knight: MeleeEnemy = main.get_node("Ebene1/Gegner1/Ritter")
	var deaths := [0]
	player.died.connect(func() -> void: deaths[0] += 1)
	var hof: Node3D = main.get_node("Ebene1/Hof")
	player.respawn(hof.global_transform)
	for i in 10:
		await physics_frame
	player.respawn(Transform3D(Basis.IDENTITY, knight.global_position + Vector3.BACK * 6.0))
	for i in 60 * 40:
		await physics_frame
		if deaths[0] > 0:
			break
	for i in 5:
		await physics_frame
	var back := player.global_position.distance_to(hof.global_position) < 2.0
	var passed: bool = deaths[0] == 1 and back and player.is_alive() and knight.state == MeleeEnemy.State.SLEEP
	print("%s Ritter kämpft im Hof, Neustart am Hof" % ("ok" if passed else "FEHLER"))
	knight_ok = passed
	main.restart()


func _run() -> void:
	Progress.path = "user://test_progress.json"  # nicht den echten Spielstand
	DirAccess.remove_absolute(Progress.path)
	Progress.load_file()
	var main: Node3D = load("res://levels/burg/burg.tscn").instantiate()
	root.add_child(main)
	main.home_scene = ""  # der Weg zurück in die Kammer steht in run_kammer_test.gd
	player = main.player
	await _check_bend(main.get_node("Weltbiegung"))
	await _check_knight(main)
	for spawn: Node in get_nodes_in_group("enemy_spawns"):
		spawn.queue_free()  # hier geht es nur um den Weg
	var reached := [false]
	var falls := [0]
	main.get_node("Ebene1/Ziel").reached.connect(func() -> void: reached[0] = true)
	var wall_ticks := 0
	var can_double := false
	var slid := false
	var last_z := player.global_position.z
	Input.action_press("move_forward")
	var full_momentum := OS.get_cmdline_user_args().has("schwung")
	for i in 60 * 60:
		if full_momentum:
			player.momentum.amount = player.stats.momentum_max
		await physics_frame
		if reached[0]:
			break
		if player.global_position.z > last_z + 3.0:
			falls[0] += 1
			wall_done = false
			print("Sturz bei z = %.1f" % last_z)
		last_z = player.global_position.z
		_steer()
		var state := player.state.name
		if state != &"Ground":
			Input.action_release("slide")
		slid = slid or state == &"Slide"
		wall_ticks = wall_ticks + 1 if state == &"WallRun" else 0
		if state == &"WallRun":
			wall_done = true
		if state == &"Ground":
			if last_z < -101.0 and last_z > -105.0:
				Input.action_press("slide")
			elif not _ground_ahead(0.6):
				can_double = true
				await _tap_jump()
		elif state == &"WallRun" and wall_ticks == 45:
			can_double = true
			await _tap_jump()
		elif state == &"Air" and can_double and player.velocity.y < -7.0 and not _ground_ahead(0.0) \
				and not (last_z < WALL_START and last_z > WALL_START - 9.0):
			can_double = false
			await _tap_jump()
	var passed: bool = reached[0] and falls[0] == 0 and slid
	print("ok      Bot schafft die Burg ohne Sturz" if passed else "FEHLER  Bot: Ziel %s, Stürze %d, zuletzt %s" % [reached[0], falls[0], player.global_position])
	quit(0 if passed and knight_ok and bend_ok else 1)


func _steer() -> void:
	var z := player.global_position.z
	var offset := (2.5 if z < WALL_START + 6.0 and not wall_done else 0.0) - player.global_position.x
	Input.action_release("move_left")
	Input.action_release("move_right")
	if absf(offset) > 0.3:
		Input.action_press("move_right" if offset > 0.0 else "move_left")


func _ground_ahead(distance: float) -> bool:
	var from := player.global_position + Vector3(0, 0.5, -distance)
	var query := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 5.0, 1)
	return not player.get_world_3d().direct_space_state.intersect_ray(query).is_empty()


func _tap_jump() -> void:
	Input.action_press("jump")
	for i in 12:
		await physics_frame
	Input.action_release("jump")
