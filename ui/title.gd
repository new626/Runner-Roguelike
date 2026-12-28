extends Node3D
## Titelbild: Veyra auf dem Wehrgang vor der Burg. Erst glimmen die Risse im Logo, dann hebt sich die Dunkelheit.

const START := "res://levels/kammer/kammer.tscn"
## Wie weit die Kamera schwebt, in Metern.
const DRIFT := Vector3(0.35, 0.12, 0.0)

var _time := 0.0
var _intro: Tween
var _is_leaving := false

@onready var _camera: Camera3D = $Camera
@onready var _camera_home := _camera.position
@onready var _menu: Control = %Menu
@onready var _settings: SettingsMenu = %Settings
@onready var _account: Account = get_node(Account.NODE)
@onready var _dark: ColorRect = %Dark
@onready var _logo: ShaderMaterial = %Logo.material


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if GameSettings.fullscreen:
		GameSettings.apply_window()
	$Veyra.show_weapon(preload("res://assets/models/katana/katana.glb"))
	$Veyra.play(&"idle", 0.0)
	%Start.pressed.connect(_start)
	_connect_window(%Options, _settings)
	_connect_window(%Account, %AccountMenu)
	_account.changed.connect(_show_account)
	_show_account()
	%Quit.pressed.connect(get_tree().quit)
	_play_intro()


func _process(delta: float) -> void:
	_time += delta
	_camera.position = _camera_home + DRIFT * Vector3(sin(_time * 0.21), sin(_time * 0.33), 0.0)


## Jede Taste überspringt den Auftakt, ohne gleich etwas auszulösen.
func _input(event: InputEvent) -> void:
	if _intro.is_running() and event.is_pressed() and not event.is_echo():
		get_viewport().set_input_as_handled()
		_intro.custom_step(60.0)


## `window` ist ein Fenster mit open() und closed, es verdeckt Menü und Logo.
func _connect_window(button: Button, window: Control) -> void:
	button.pressed.connect(func() -> void:
		_menu.hide()
		%Logo.hide()
		window.open())
	window.closed.connect(func() -> void:
		_menu.show()
		%Logo.show()
		button.grab_focus())


func _show_account() -> void:
	%Account.text = "Konto:  %s" % _account.nick if _account.is_signed_in() else "Anmelden"


func _play_intro() -> void:
	_logo.set_shader_parameter("crack", 0.0)
	_logo.set_shader_parameter("stone", 0.0)
	_menu.modulate.a = 0.0
	_intro = create_tween()
	_intro.tween_property(_logo, "shader_parameter/crack", 1.0, 0.9).set_delay(0.3)
	_intro.tween_property(_logo, "shader_parameter/stone", 1.0, 1.4)
	_intro.parallel().tween_property(_dark, "color:a", 0.0, 1.8)
	_intro.tween_property(_menu, "modulate:a", 1.0, 0.4)
	%Start.grab_focus()


func _start() -> void:
	if _is_leaving:
		return
	_is_leaving = true
	var fade := create_tween()
	fade.tween_property(%Fade, "color:a", 1.0, 0.5)
	await fade.finished
	get_tree().change_scene_to_file(START)
