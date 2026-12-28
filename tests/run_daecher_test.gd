extends SceneTree
## Läuft die Dachstrecke ohne Sturz bis zum Ziel. Lenkt nur mit den normalen Tasten.
## godot --headless --fixed-fps 60 --path . --script tests/run_daecher_test.gd -- oben schwung hart
## Ohne Zusätze: unterer Weg, kein Schwung, weiche Kameradrehung.

## Je Stück: ab welchem Weg (Meter), was tun, und auf welches x zusteuern.
const ROUTES := {
	"Dachspruenge": [[0, "", 0], [12.4, "jump", -1.2], [27.4, "jump", 1.2], [42.4, "double", 0]],
	"Schlucht": [[0, "", 0], [15, "", 1.4], [20.5, "jump", 1.6], [58, "", 0]],
	"Rutschgasse": [[0, "", 0], [6.5, "slide", 0], [12.8, "jump", 0], [22.5, "slide", 0], [29.3, "jump", 0],
			[39.5, "slide", 0], [45.5, "slide", 0]],
	"unten": [[0, "", 0], [7, "", 3.4], [14.8, "", -3.4], [19.1, "", 3.4], [23.4, "", -3.4], [27.7, "", 3.4], [34.8, "", 1], [38.8, "slide", 0],
			[43, "", -3.4], [49, "", 0], [53.4, "jump", 0]],
	"oben": [[0, "", 3], [6.4, "double", 3], [18.4, "double", 3], [28.4, "jump", 6], [45, "", 3],
			[52.9, "jump", 0]],
}

var player: Player
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	Progress.path = "user://test_daecher.json"  # nicht den echten Spielstand
	Progress.load_file()
	var args := OS.get_cmdline_user_args()
	GameSettings.hard_camera_cut = "hart" in args
	var full := "schwung" in args
	var main: Node3D = load("res://levels/burg/burg.tscn").instantiate()
	root.add_child(main)
	main.home_scene = ""
	player = main.player
	var track: Node3D = main.get_node("Ebene3")
	var reached := [false]
	for goal: Goal in track.find_children("*", "Goal", true, false):
		goal.reached.connect(func() -> void: reached[0] = true)
	main.start_at(3)
	var falls := [0]
	player.respawned.connect(func() -> void: falls[0] += 1)
	var wall_runs := {}
	var turns := 0
	var was := &""
	var split := 0
	var ticks := 0
	var wall_ticks := 0
	var piece: Node3D = track.get_node("Dachspruenge")
	var step := -1
	var double := false
	while not reached[0] and falls[0] == 0 and ticks < 60 * 45:
		if full:
			player.momentum.amount = player.stats.momentum_max
		for next: Node3D in track.get_children():
			if next == piece or not next.has_method("exit_transform"):
				continue
			var there := next.to_local(player.global_position)
			var is_after := next.get_index() == piece.get_index() + 1
			if is_after and turns > 0 and was == &"LevelTurn" and player.state.name != &"LevelTurn" and piece is KerkerGang \
					or is_after and there.z < 0.0 and there.z > -6.0 and absf(there.x) < 4.0 and absf(there.y) < 3.0:
				piece = next
				step = -1
				if piece.name == &"ZweiWege":
					split = ticks
		var at := piece.to_local(player.global_position)
		var name := String(piece.name)
		if name == "ZweiWege":
			name = "oben" if "oben" in args else "unten"
		var route: Array = ROUTES.get(name, [[0, "", 0]])
		if step + 1 < route.size() and -at.z >= route[step + 1][0]:
			step += 1
			double = route[step][1] == "double"
			if route[step][1]:
				_tap("jump" if double else route[step][1])
		var x: float = route[maxi(step, 0)][2]
		var sideways := clampf((x - at.x) * 0.8, -1.0, 1.0)
		if player.state.name == &"WallRun":
			sideways = 0.0
			wall_ticks += 1
			if was != &"WallRun":
				wall_runs[name] = wall_runs.get(name, 0) + 1
				wall_ticks = 0
			if wall_ticks == 33:
				_tap("jump")
		elif name == "Schlucht" and wall_runs.has(name) and wall_runs[name] < 3:
			sideways = -1.0 if wall_runs[name] == 1 else 1.0  # hinüber zur nächsten Wand
		elif double and not player.is_on_floor() and player.velocity.y < 1.0 and player.air_jumps_left > 0:
			_tap("jump")
			double = false
		if player.state.name == &"LevelTurn" and was != &"LevelTurn":
			turns += 1
			was = &"LevelTurn"
		elif player.state.name != &"LevelTurn":
			was = player.state.name
		_hold(sideways)
		if "spur" in args and ticks % 6 == 0:
			print("%s %.1f %.1f %.1f %s" % [name, -at.z, at.x, at.y, was])
		await physics_frame
		ticks += 1
	_check("Ziel erreicht ohne Sturz (zuletzt %s bei %s)" % [piece.name, piece.to_local(player.global_position)], reached[0] and falls[0] == 0)
	_check("drei Drops: %d" % turns, turns == 3)
	_check("drei Wandläufe in der Schlucht: %d" % wall_runs.get("Schlucht", 0), wall_runs.get("Schlucht", 0) == 3)
	_check("nur oben ein Wandlauf", wall_runs.get("oben", 0) == int("oben" in args) and not wall_runs.has("unten"))
	print("Zeit gesamt %.1f s, letztes Stück %.1f s" % [ticks / 60.0, (ticks - split) / 60.0])
	print("%d Fehler" % failures if failures else "Alle Tests bestanden")
	quit(1 if failures else 0)


func _hold(sideways: float) -> void:
	Input.action_press("move_forward")
	Input.action_press("move_right", maxf(sideways, 0.0))
	Input.action_press("move_left", maxf(-sideways, 0.0))


func _tap(action: String) -> void:
	Input.action_press(action)
	create_timer(0.35 if action == "jump" else 0.1, true, true).timeout.connect(func() -> void: Input.action_release(action))


func _check(label: String, passed: bool) -> void:
	print(("ok      " if passed else "FEHLER  ") + label)
	if not passed:
		failures += 1
