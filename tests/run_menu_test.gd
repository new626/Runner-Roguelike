extends SceneTree
## Titelbild, Einstellungen und Pause über echte Tasten.
## godot --headless --fixed-fps 60 --path . --script tests/run_menu_test.gd

const TITLE := "res://ui/title.tscn"
const KAMMER := "res://levels/kammer/kammer.tscn"
const BURG := "res://levels/burg/burg.tscn"

var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	Progress.path = "user://test_menu.json"  # nicht den echten Spielstand
	Progress.load_file()
	GameSettings.path = "user://test_menu.cfg"
	_check("Titelbild ist die Startszene", ProjectSettings.get_setting("application/run/main_scene") == TITLE)
	change_scene_to_file(TITLE)
	await _arrive(TITLE)
	await _press(KEY_ENTER)
	_check("Erste Taste überspringt nur den Auftakt",
			current_scene.scene_file_path == TITLE and current_scene.get_node("%Menu").modulate.a == 1.0)

	await _press(KEY_DOWN)
	await _press(KEY_ENTER)
	var settings: SettingsMenu = current_scene.get_node("%Settings")
	_check("Einstellungen gehen auf", settings.visible)
	var before := GameSettings.hard_camera_cut
	await _press(KEY_DOWN)
	await _press(KEY_ENTER)
	var file := ConfigFile.new()
	file.load(GameSettings.path)
	_check("Einstellung wird gespeichert",
			GameSettings.hard_camera_cut != before and file.get_value("camera", "hard_cut") != before)
	await _press(KEY_ESCAPE)
	_check("Esc führt zurück ins Titelmenü", not settings.visible and current_scene.get_node("%Options").has_focus())
	await _press(KEY_DOWN)
	await _press(KEY_ENTER)
	var account: AccountMenu = current_scene.get_node("%AccountMenu")
	_check("Anmeldung geht auf", account.visible)
	account.close()
	_check("Zurück aus der Anmeldung", current_scene.get_node("%Account").has_focus())
	await _press(KEY_UP)
	await _press(KEY_UP)
	await _press(KEY_ENTER)
	_check("Spiel starten führt in die Kammer", await _arrive(KAMMER))

	await _ticks(150)
	var pause := _pause_menu()
	await _press(KEY_ESCAPE)
	_check("Esc hält das Spiel an", paused and pause.visible)
	_check("In der Kammer fehlt der Weg zurück in die Kammer", not pause.get_node("%Home").visible)
	var height: float = current_scene.player.global_position.y
	await _press(KEY_SPACE)
	await _ticks(6)
	_check("Weiterspielen mit Leertaste löst keinen Sprung aus",
			not paused and not pause.visible and absf(current_scene.player.global_position.y - height) < 0.05)
	await _press(KEY_ESCAPE)
	await _press(KEY_DOWN)
	await _press(KEY_ENTER)
	await _press(KEY_ESCAPE)
	_check("Esc in den Einstellungen führt zur Pause", paused and pause.visible and pause.get_node("%Settings").has_focus())
	await _press(KEY_ESCAPE)
	await _ticks(3)
	_check("Nochmal Esc spielt weiter", not paused)

	change_scene_to_file(BURG)
	await _arrive(BURG)
	await _ticks(5)
	await _press(KEY_ESCAPE)
	_pause_menu().get_node("%Home").pressed.emit()
	_check("Aus der Burg zurück in die Kammer", await _arrive(KAMMER) and not paused)
	await _ticks(5)
	await _press(KEY_ESCAPE)
	_pause_menu().get_node("%ToTitle").pressed.emit()
	_check("Zurück zum Titelbild", await _arrive(TITLE) and not paused)

	DirAccess.remove_absolute(GameSettings.path)
	DirAccess.remove_absolute(Progress.path)
	print("%d Fehler" % failures if failures else "Alle Tests bestanden")
	quit(1 if failures else 0)


func _pause_menu() -> PauseMenu:
	return current_scene.find_children("*", "PauseMenu", true, false)[0]


func _press(key: Key) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.physical_keycode = key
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
