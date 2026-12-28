class_name SettingsMenu
extends Control
## Einstellungen, vom Titelbild und aus der Pause. Jede Änderung gilt und speichert sofort.

signal closed

@onready var _fullscreen: Button = %Fullscreen
@onready var _camera: Button = %Camera


func _ready() -> void:
	hide()
	_fullscreen.pressed.connect(func() -> void:
		GameSettings.fullscreen = not GameSettings.fullscreen
		GameSettings.apply_window()
		_changed())
	_camera.pressed.connect(func() -> void:
		GameSettings.hard_camera_cut = not GameSettings.hard_camera_cut
		_changed())
	%Back.pressed.connect(close)


func _unhandled_input(event: InputEvent) -> void:
	if visible and (event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"pause")):
		get_viewport().set_input_as_handled()
		close()


func open() -> void:
	_refresh()
	show()
	_fullscreen.grab_focus()


func close() -> void:
	hide()
	closed.emit()


func _changed() -> void:
	GameSettings.save()
	_refresh()


func _refresh() -> void:
	_fullscreen.text = "Vollbild:  %s" % ("An" if GameSettings.fullscreen else "Aus")
	_camera.text = "Drehung beim Fallen:  %s" % ("Schnitt" if GameSettings.hard_camera_cut else "Weich")
