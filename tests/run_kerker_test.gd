extends SceneTree
## Läuft durch den Kerker und hält dabei nur "vorwärts". Prüft beide 90°-Schächte, weich und hart, ohne und mit vollem Schwung.
## godot --headless --fixed-fps 60 --path . --script tests/run_kerker_test.gd

var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	Progress.path = "user://test_kerker.json"  # nicht den echten Spielstand
	Progress.load_file()
	var main: Node3D = load("res://levels/burg/burg.tscn").instantiate()
	root.add_child(main)
	main.home_scene = ""  # hier geht es nur um den Weg
	var player: Player = main.player
	var rig: CameraRig = main.camera_rig
	var saved := GameSettings.hard_camera_cut
	var reached := [false]
	for goal: Goal in main.get_node("Ebene2").find_children("*", "Goal", true, false):
		goal.reached.connect(func() -> void: reached[0] = true)
	var respawns := [0]
	player.respawned.connect(func() -> void: respawns[0] += 1)

	for case in 4:
		var hard_cut := case % 2 == 1
		var full_momentum := case >= 2
		var mode := ("hart" if hard_cut else "weich") + (", Schwung" if full_momentum else "")
		GameSettings.hard_camera_cut = hard_cut
		reached[0] = false
		main.start_at(2)
		respawns[0] = 0
		Input.action_press("move_forward")
		var turns: Array[float] = []
		var speed := 0.0
		for i in 60 * 30:
			player.momentum.amount = player.stats.momentum_max if full_momentum else 0.0
			var before := player.state.name
			if before != &"LevelTurn":
				speed = player.horizontal_speed()
			var view := rig.yaw
			var hidden := 0
			await physics_frame
			if player.state.name == &"LevelTurn" and before != &"LevelTurn":
				while player.state.name == &"LevelTurn":
					await physics_frame
					hidden += int(_is_hidden(player, rig))
				turns.append(rad_to_deg(angle_difference(view, rig.yaw)))
				var forward := Vector3.FORWARD.rotated(Vector3.UP, rig.yaw)
				_check("%s: Tempo bleibt und zeigt nach vorn" % mode, player.velocity.dot(forward) > speed - 0.5)
				_check("%s: Figur bleibt sichtbar" % mode, hidden == 0)
				_check("%s: noch in der Luft" % mode, not player.is_on_floor())
			if reached[0]:
				break
		Input.action_release("move_forward")
		_check("%s: erst rechts, dann links %s" % [mode, turns],
				turns.size() == 2 and absf(turns[0] + 90.0) < 0.1 and absf(turns[1] - 90.0) < 0.1)
		_check("%s: Ziel erreicht, kein Neustart" % mode, reached[0] and respawns[0] == 0)
	GameSettings.hard_camera_cut = saved
	print("%d Fehler" % failures if failures else "Alle Tests bestanden")
	quit(1 if failures else 0)


func _is_hidden(player: Player, rig: CameraRig) -> bool:
	var eye := rig.get_node("Pivot/Camera3D") as Node3D
	var query := PhysicsRayQueryParameters3D.create(eye.global_position, player.global_position + Vector3.UP * 1.2, 1)
	return not player.get_world_3d().direct_space_state.intersect_ray(query).is_empty()


func _check(label: String, passed: bool) -> void:
	print(("ok      " if passed else "FEHLER  ") + label)
	if not passed:
		failures += 1
