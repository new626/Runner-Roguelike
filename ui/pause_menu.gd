class_name PauseMenu
extends CanvasLayer
## Hält das Spiel an (Esc, Start). Läuft selbst weiter, darum `process_mode` Always.
## Vor `home_chosen` und `title_chosen` ist die Pause schon aufgehoben, sonst bliebe die Blende stehen.

signal home_chosen
signal title_chosen

## In der Startkammer gibt es keinen Weg zurück in die Kammer.
var has_home := true

@onready var _menu: Control = $Menu
@onready var _settings: SettingsMenu = $Settings


func _ready() -> void:
	hide()
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	%Home.visible = has_home
	%Resume.pressed.connect(close)
	%Settings.pressed.connect(func() -> void:
		_menu.hide()
		_settings.open())
	_settings.closed.connect(func() -> void:
		_menu.show()
		%Settings.grab_focus())
	%Home.pressed.connect(_leave.bind(home_chosen))
	%ToTitle.pressed.connect(_leave.bind(title_chosen))


func _unhandled_input(event: InputEvent) -> void:
	if visible and (event.is_action_pressed(&"pause") or event.is_action_pressed(&"ui_cancel")):
		get_viewport().set_input_as_handled()
		close()
	elif not get_tree().paused and event.is_action_pressed(&"pause"):
		get_viewport().set_input_as_handled()
		open()


func open() -> void:
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	show()
	%Resume.grab_focus()


func close() -> void:
	hide()
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	# Zwei Ticks warten, sonst springt oder dasht die Figur mit demselben Tastendruck.
	await get_tree().physics_frame
	await get_tree().physics_frame
	get_tree().paused = false


func _leave(chosen: Signal) -> void:
	await close()
	chosen.emit()
