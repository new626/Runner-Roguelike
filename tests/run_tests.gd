extends SceneTree
## Spielt main.tscn über echte Eingaben und prüft Bewegung, Drehung und Kampf.

const MAIN := preload("res://main.tscn")

var main: Node3D
var player: Player
var rig: CameraRig
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	Progress.path = "user://test_progress.json"  # nicht den echten Spielstand
	DirAccess.remove_absolute(Progress.path)
	Progress.load_file()
	main = MAIN.instantiate()
	root.add_child(main)
	player = main.player
	rig = main.camera_rig
	await _test_run()
	await _test_jumps()
	await _test_coyote_and_buffer()
	await _test_dash()
	await _test_level_turn(false)
	await _test_level_turn(true)
	await _test_fall_respawns()
	await _test_combo()
	await _test_scythe()
	await _test_attack_cancel()
	await _test_attack_stops_at_edge()
	await _test_wall_run()
	await _test_slide()
	await _test_momentum()
	await _test_whole_course()
	await _test_enemy_models()
	main.queue_free()
	await process_frame
	await preload("res://tests/knight_test.gd").new().run(self)
	await preload("res://tests/skeleton_test.gd").new().run(self)
	await preload("res://tests/archer_test.gd").new().run(self)
	print("%d Fehler" % failures if failures else "Alle Tests bestanden")
	quit(1 if failures else 0)


func _test_enemy_models() -> void:
	for figure: String in ["ronin", "shogun", "knight", "skeleton", "archer"]:
		var model: EnemyModel = load("res://assets/models/%s/%s.tscn" % [figure, figure]).instantiate()
		root.add_child(model)
		await process_frame
		_check("%s hat Klingenknochen" % figure, model.skeleton.find_bone("Blade_1") >= 0)
		for clip: String in ["idle", "walk", "run", "hit"]:
			_check("%s kann %s" % [figure, clip], model.player.has_animation(clip))
		_check("%s kann sterben" % figure, model.player.has_animation("death") or model.has_node("BoneCollapse"))
		model.queue_free()


func _test_run() -> void:
	await _place(Vector3(0, 0, 4))
	Input.action_press("move_forward")
	await _ticks(30)
	_check("Laufen erreicht Zieltempo", is_equal_approx(player.horizontal_speed(), player.stats.run_speed))
	_check("Laufen geht nach -Z", player.velocity.z < 0.0)
	_release_all()
	await _ticks(20)
	_check("Figur bleibt stehen", player.horizontal_speed() < 0.01)


func _test_jumps() -> void:
	await _place(Vector3(0, 0, 0))
	var single := await _jump_height(false)
	var double := await _jump_height(true)
	_check("Sprunghöhe %.2f" % single, single > 1.8 and single < 2.3)
	_check("Doppelsprung höher: %.2f" % double, double > single + 1.2)
	Input.action_press("jump")
	await _ticks(3)
	Input.action_release("jump")
	var short := 0.0
	for i in 60:
		await physics_frame
		short = maxf(short, player.global_position.y)
	_check("Kurzes Tippen springt niedriger: %.2f" % short, short < single * 0.7)


func _jump_height(double: bool) -> float:
	var top := 0.0
	Input.action_press("jump")
	for i in 90:
		await physics_frame
		top = maxf(top, player.global_position.y)
		if double and i == 20:
			Input.action_release("jump")
		if double and i == 21:
			Input.action_press("jump")
	Input.action_release("jump")
	return top


func _test_coyote_and_buffer() -> void:
	# Über die Kante laufen und erst danach springen: zählt noch als Bodensprung.
	await _place(Vector3(0, 0, -30))
	Input.action_press("move_forward")
	while player.is_on_floor():
		await physics_frame
	await _ticks(2)
	Input.action_press("jump")
	await _ticks(2)
	_check("Coyote-Time spart den Doppelsprung", player.velocity.y > 5.0 and player.air_jumps_left == 1)
	_release_all()

	# Kurz vor der Landung ohne freien Luftsprung drücken: springt beim Aufsetzen.
	await _place(Vector3(0, 0, 0))
	player.global_position.y = 1.5
	player.air_jumps_left = 0
	player.coyote_left = 0.0
	while player.global_position.y > 0.4:
		await physics_frame
	Input.action_press("jump")
	await _ticks(6)
	_check("Jump-Buffer springt beim Aufsetzen", player.velocity.y > 5.0)
	_release_all()


func _test_dash() -> void:
	await _place(Vector3(0, 0, 4))
	await _tap("dash")
	_check("Dash macht unverwundbar", player.is_invulnerable())
	await _ticks(20)
	_check("Unverwundbarkeit endet", not player.is_invulnerable())
	var distance := 4.0 - player.global_position.z
	_check("Dash-Weite %.1f m" % distance, distance > 4.0 and distance < 7.0)


func _test_level_turn(hard_cut: bool) -> void:
	var label := "Harter Schnitt" if hard_cut else "Weiche Drehung"
	GameSettings.hard_camera_cut = hard_cut
	await _place(Vector3(2, 0, -130))
	Input.action_press("move_forward")
	while player.state.name != &"LevelTurn":
		await physics_frame
	var speed_before := player.horizontal_speed()
	var hidden := 0
	while player.state.name == &"LevelTurn":
		await physics_frame
		hidden += int(_is_player_hidden())
	_check(label + ": Figur bleibt sichtbar", hidden == 0)
	_check(label + ": Kamera um 180° gedreht", absf(absf(rig.yaw) - PI) < 0.001)
	_check(label + ": noch in der Luft", not player.is_on_floor())
	_check(label + ": Tempo bleibt erhalten", absf(player.horizontal_speed() - speed_before) < 0.5)
	_check(label + ": Vorwärts ist jetzt +Z", player.velocity.z > 0.0)
	_check(label + ": kein seitlicher Versatz", absf(player.global_position.x - 2.0) < 0.2)
	await _ticks(60)
	_check(label + ": auf Ebene 2 gelandet", player.is_on_floor() and player.global_position.y < -25.0)
	_release_all()
	GameSettings.hard_camera_cut = false


func _test_fall_respawns() -> void:
	await _place(Vector3(0, 0, -70))
	player.global_position.x = 8.0
	await _ticks(90)
	_check("Sturz setzt an den letzten Checkpoint", player.is_on_floor() and absf(player.global_position.x) < 0.1)


func _test_combo() -> void:
	var dummy: TrainingDummy = main.get_node("Ebene1/Puppe1")
	var behind: TrainingDummy = main.get_node("Ebene1/Puppe2")
	await _place(dummy.global_position + Vector3(0.5, 0, 2.0))
	behind.global_position = player.global_position + Vector3(0, 0, 1.5)
	var hits: Array[StringName] = []
	var record := func(attack: AttackData) -> void: hits.append(attack.animation)
	player.hit_landed.connect(record)
	for i in 90:
		if i % 8 == 0 and hits.size() < 3:
			Input.action_press("attack")
		elif i % 8 == 2:
			Input.action_release("attack")
		await physics_frame
	player.hit_landed.disconnect(record)
	var hero: HeroModel = player.get_node("Visual/Model/Hero")
	for attack: AttackData in player.weapons.reduce(
			func(all: Array, weapon: WeaponData) -> Array: return all + weapon.combo, []):
		var clip: StringName = PlayerVisual.ATTACKS[attack.animation][0]
		_check("Held hat die Bewegung %s" % clip, hero.player.has_animation(clip))
	_check("Kombo trifft einmal pro Schlag: %s" % [hits], str(hits) == str([&"slash_1", &"slash_2", &"finisher"]))
	_check("Schaden summiert sich", dummy.health == dummy.max_health - 40)
	_check("Ziel im Rücken bleibt unberührt", behind.health == behind.max_health)
	_check("Kombo endet von selbst", player.state.name == &"Ground")


## Stern am Sensenkopf, von der Figur aus gesehen (vorn ist -Z).
func _scythe_head(hero: HeroModel) -> Vector3:
	return hero.global_transform.affine_inverse() * (hero.weapon.global_transform * Vector3(0.17, -0.03, -1.19))


func _test_scythe() -> void:
	var left: TrainingDummy = main.get_node("Ebene1/Puppe1")
	var right: TrainingDummy = main.get_node("Ebene1/Puppe2")
	await _place(Vector3(0, 0, 4))
	var hero: HeroModel = player.get_node("Visual/Model/Hero")
	await _tap("switch_weapon")
	_check("Wechsel zur Sense", player.weapon.display_name == "Sense")
	await _ticks(30)
	_check("Sense liegt im Stand auf der Schulter: Blatt hinter ihr und über dem Kopf", _scythe_head(hero).z > 0.3 and _scythe_head(hero).y > 1.6)
	_check("Die Hand zeigt nur die Sense", hero.weapon != hero.katana and hero.weapon.visible and not hero.katana.visible)

	left.health = left.max_health
	right.health = right.max_health
	left.global_position = player.global_position + Vector3(-1.2, 0, -2.0)
	right.global_position = player.global_position + Vector3(1.2, 0, -2.0)
	await _tap("attack", 12)
	_check("Zum Schlag kommt die Sense von der Schulter", hero.weapon.transform.is_equal_approx(hero.katana.transform))
	await _ticks(18)
	_check("Ein Sensenhieb trifft zwei Gegner: %d, %d" % [left.health, right.health],
			left.health == left.max_health - 18 and right.health == right.max_health - 18)
	while player.state.name == &"Attack":
		await physics_frame

	# Wechsel mitten in der Kombo: erst im Kombo-Fenster, der zweite Schlag ist der der Karambits.
	var attacks: Array[StringName] = []
	var record := func(attack: AttackData) -> void: attacks.append(attack.animation)
	player.attack_started.connect(record)
	await _tap("attack")
	await _tap("switch_weapon")
	_check("Im Schlag bleibt die Waffe", player.weapon.display_name == "Sense")
	while player.weapon.display_name == "Sense" and player.state.name == &"Attack":
		await physics_frame
	await _tap("attack")
	player.attack_started.disconnect(record)
	_check("Kombo läuft mit der neuen Waffe weiter: %s" % [attacks], str(attacks) == str([&"scythe_1", &"karambit_2"]))
	_check("Karambits in beiden Händen", hero.off_hand != null and hero.off_hand.visible and hero.weapon.visible)
	while player.state.name == &"Attack":
		await physics_frame

	attacks.clear()
	await _place(Vector3(0, 0, 4))
	left.health = left.max_health
	left.global_position = player.global_position + Vector3(0, 0, -1.6)
	right.global_position.x = 6.0
	record = func(attack: AttackData) -> void: attacks.append(attack.animation)
	player.hit_landed.connect(record)
	for i in 100:
		if i % 6 == 0 and attacks.size() < 4:
			Input.action_press("attack")
		elif i % 6 == 2:
			Input.action_release("attack")
		await physics_frame
	player.hit_landed.disconnect(record)
	_check("Vier Karambit-Schläge treffen: %s" % [attacks],
			str(attacks) == str([&"karambit_1", &"karambit_2", &"karambit_3", &"karambit_4"]))
	var off_hand := hero.off_hand
	await _tap("switch_weapon")
	_check("Katana wieder allein in der Hand", player.weapon.display_name == "Katana"
			and hero.weapon.visible and hero.off_hand == null and not off_hand.visible)
	# Aus dem Weg für die nächsten Tests.
	left.global_position.x = -6.0
	right.global_position.x = 6.0


func _test_attack_cancel() -> void:
	for action: String in ["dash", "jump"]:
		await _place(Vector3(0, 0, 4))
		await _tap("attack")
		await _ticks(8)
		var attacking := player.state.name == &"Attack" and player.hitbox.active
		await _tap(action)
		_check("Angriff abbrechbar mit " + action,
				attacking and player.state.name != &"Attack" and not player.hitbox.active)


func _test_attack_stops_at_edge() -> void:
	# Mitten im Lauf auf die Kante zu, "vorwärts" bleibt gedrückt.
	await _place(Vector3(0, 0, -30))
	Input.action_press("move_forward")
	while player.global_position.z > -33.0:
		await physics_frame
	for i in 60:
		if i % 6 == 0:
			Input.action_press("attack")
		elif i % 6 == 3:
			Input.action_release("attack")
		if player.state.name == &"Ground" and i > 6:
			break
		await physics_frame
	_check("Schläge stoppen an der Kante", player.is_on_floor() and player.global_position.z > -34.4)
	_release_all()


func _test_wall_run() -> void:
	# Wand1 rechts in Ebene 3 (Ursprung 0, -52, -52), Wand2 links.
	for case: Array in [[3.3, -36.0, 1], [-2.8, -72.0, -1]]:
		var side: String = "rechts" if case[2] == 1 else "links"
		main.start_at(3)
		await _ticks(2)
		await _place(Vector3(case[0], -52, case[1] - 52.0 + 4.0))
		Input.action_press("move_forward")
		await _ticks(18)
		Input.action_press("jump")
		for i in 40:
			await physics_frame
			if player.state.name == &"WallRun":
				break
		_check("Wallrun %s startet" % side, player.state.name == &"WallRun" and player.wall_side == case[2])
		var hero: HeroModel = player.get_node("Visual/Model/Hero")
		await physics_frame
		_check("Wallrun %s hat eine Bewegung" % side, hero.player.current_animation.begins_with("wall_run"))
		var start := player.global_position
		Input.action_release("jump")
		await _ticks(30)
		_check("Wallrun %s hält Höhe und Tempo" % side, player.state.name == &"WallRun"
				and player.global_position.y > start.y - 0.5 and start.z - player.global_position.z > 5.0)
		await _tap("jump")
		_check("Absprung %s stößt von der Wand ab" % side,
				player.velocity.y > 5.0 and player.velocity.x * case[2] < -4.0)
		await _ticks(20)
		_check("Dieselbe Wand %s zählt nicht doppelt" % side, player.state.name == &"Air")
		_release_all()


func _test_slide() -> void:
	main.start_at(1)
	# Balken quer über die Bahn, 1,1 m Durchlass, 9 m tief.
	var beam := CSGBox3D.new()
	beam.size = Vector3(9, 4, 9)
	beam.position = Vector3(0, 3.1, -7.5)
	beam.use_collision = true
	main.add_child(beam)

	await _place(Vector3(0, 0, 4))
	Input.action_press("move_forward")
	await _ticks(60)
	_check("Laufen passt nicht unter den Balken", player.global_position.z > -3.0)

	await _place(Vector3(0, 0, 6))
	Input.action_press("move_forward")
	while player.global_position.z > 0.0:
		await physics_frame
	await _tap("slide")
	_check("Rutschen startet", player.state.name == &"Slide")
	await _ticks(20)
	await _tap("jump")
	_check("Unter dem Balken kein Sprung", player.state.name == &"Slide" and player.is_on_floor())
	player.take_hit(1, Vector3.ZERO, 0.0)
	await _ticks(2)
	_check("Treffer unter dem Balken: bleibt unten", player.state.name == &"Hurt" and player.is_low)
	await _ticks(25)
	_check("Danach geht es geduckt weiter", player.state.name == &"Slide" and not player.can_stand())
	for i in 180:
		await physics_frame
		if player.state.name == &"Ground" and not player.is_low:
			break
	_check("Drunter durch gibt Schwung", player.momentum.amount > 0.0)
	_check("Kommt hinten heraus und steht auf", not player.is_low and player.global_position.z < -12.0)
	beam.queue_free()

	await _place(Vector3(0, 0, 6))
	Input.action_press("move_forward")
	await _ticks(20)
	await _tap("slide")
	var start := player.global_position.z
	while player.state.name == &"Slide":
		await physics_frame
	var distance := start - player.global_position.z
	_check("Rutsch-Weite %.1f m" % distance, distance > 6.5 and distance < 10.0)
	await _ticks(15)
	await _tap("slide")
	await _ticks(5)
	await _tap("jump")
	_check("Sprung aus dem Rutschen", player.state.name == &"Air" and player.velocity.y > 5.0)
	_release_all()


func _test_momentum() -> void:
	var stats := player.stats
	await _place(Vector3(0, 0, 0))
	await _jump_height(true)
	_check("Hüpfen auf der Stelle gibt keinen Schwung", player.momentum.amount == 0.0)

	await _place(Vector3(0, 0, -28))
	Input.action_press("move_forward")
	while player.global_position.z > -33.5:
		await physics_frame
	await _tap("jump", 12)
	while not player.is_on_floor():
		await physics_frame
	await _ticks(10)
	_check("Sprung über die Lücke gibt Schwung", is_equal_approx(player.momentum.amount, stats.momentum_step))
	_check("Schwung macht schneller", player.horizontal_speed() > stats.run_speed * 1.03)
	_release_all()

	for i in 20:
		player.momentum.gain()
	_check("Schwung hat eine Obergrenze", is_equal_approx(player.momentum.amount, stats.momentum_max))
	await _ticks(int(stats.momentum_hold * 60.0) - 10)
	_check("Schwung hält eine Weile", is_equal_approx(player.momentum.amount, stats.momentum_max))
	await _ticks(int(stats.momentum_max / stats.momentum_fade * 60.0) + 20)
	_check("Danach klingt er ab", player.momentum.amount == 0.0)
	player.momentum.gain()
	player.take_hit(1, Vector3.ZERO, 0.0)
	_check("Ein Treffer nimmt den Schwung", player.momentum.amount == 0.0)
	await _ticks(40)

	var dummy: TrainingDummy = main.get_node("Ebene1/Puppe1")
	await _ticks(180)  # falls sie noch vom letzten Test am Boden liegt
	await _place(dummy.global_position + Vector3(0, 0, 1.8))
	dummy.health = 1
	await _tap("attack")
	await _ticks(20)
	_check("Besiegter Gegner gibt Schwung", is_equal_approx(player.momentum.amount, stats.momentum_step))


## Ein Bot läuft die ganze Strecke. Beweist, dass jede Lücke schaffbar ist.
func _test_whole_course() -> void:
	main.restart()
	await _ticks(10)
	Input.action_press("move_forward")
	var goal := main.get_node("Ebene3/Ziel") as Goal
	var reached := [false]
	goal.reached.connect(func() -> void: reached[0] = true)
	var second_jump := false
	var wall_ticks := 0
	for i in 60 * 60:
		await physics_frame
		if reached[0]:
			break
		_steer_bot()
		if player.state.name != &"WallRun":
			wall_ticks = 0
		var ahead := _ground_ahead(0.6)
		if player.state.name == &"Ground" and (not ahead or player.is_on_wall()) and not _over_shaft():
			second_jump = true
			await _tap("jump", 12)
		elif player.state.name == &"WallRun":
			wall_ticks += 1
			if wall_ticks == 45:
				second_jump = true
				await _tap("jump", 12)
			continue
		elif player.state.name == &"Air" and second_jump and player.velocity.y < 1.0 and not _ground_ahead(0.0):
			second_jump = false
			await _tap("jump", 12)
			if player.global_position.y > -5.0 and not _ground_ahead(3.0):
				await _tap("dash")
	_release_all()
	_check("Bot schafft die ganze Strecke", reached[0])


## Hält die Figur auf der Bahnmitte oder über der nächsten Insel.
func _steer_bot() -> void:
	var goal_x := 0.0
	for island: String in ["Insel1", "Insel2"]:
		var node: Node3D = main.get_node("Ebene2/" + island)
		var ahead := node.global_position.z - player.global_position.z
		if player.global_position.y < -20.0 and player.global_position.y > -40.0 and ahead > -2.0 and ahead < 9.0:
			goal_x = node.global_position.x
			break
	for wall: String in ["Wand1", "Wand2", "Wand3"]:
		var node: CSGBox3D = main.get_node("Ebene3/" + wall)
		var from_start := node.global_position.z + node.size.z * 0.5 - player.global_position.z
		if player.global_position.y < -48.0 and from_start > -9.0 and from_start < node.size.z - 5.0:
			goal_x = node.global_position.x - signf(node.global_position.x) * 0.9
	var offset := goal_x - player.global_position.x
	var right := Vector3.RIGHT.rotated(Vector3.UP, rig.yaw).x
	Input.action_release("move_left")
	Input.action_release("move_right")
	if absf(offset) > 0.4:
		Input.action_press("move_right" if offset * right > 0.0 else "move_left")


func _is_player_hidden() -> bool:
	var chest := player.global_position + Vector3.UP * 1.2
	var query := PhysicsRayQueryParameters3D.create(rig.get_node("Pivot/Camera3D").global_position, chest, 1)
	return not player.get_world_3d().direct_space_state.intersect_ray(query).is_empty()


func _ground_ahead(distance: float) -> bool:
	var from := player.global_position + Vector3.UP * 0.5 \
			+ Vector3.FORWARD.rotated(Vector3.UP, rig.yaw) * distance
	var query := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 5.0, 1)
	return not player.get_world_3d().direct_space_state.intersect_ray(query).is_empty()


func _over_shaft() -> bool:
	for shaft: Node3D in get_nodes_in_group("transitions"):
		var local := shaft.to_local(player.global_position + Vector3.FORWARD.rotated(Vector3.UP, rig.yaw))
		var center: Vector3 = shaft.get_node("Shape").position
		if absf(local.y) < 2.0 and absf(local.z - center.z) < 11.5:
			return true
	return false


func _place(position: Vector3) -> void:
	_release_all()
	player.respawn(Transform3D(Basis.IDENTITY, position))
	player.dash_cooldown_left = 0.0
	rig.snap_to_target(0.0)
	await _ticks(10)


func _tap(action: String, hold := 2) -> void:
	Input.action_press(action)
	await _ticks(hold)
	Input.action_release(action)


func _release_all() -> void:
	for action in ["move_forward", "move_back", "move_left", "move_right", "jump", "dash", "attack", "slide"]:
		Input.action_release(action)


func _ticks(count: int) -> void:
	for i in count:
		await physics_frame


func _check(label: String, passed: bool) -> void:
	print(("ok      " if passed else "FEHLER  ") + label)
	if not passed:
		failures += 1
