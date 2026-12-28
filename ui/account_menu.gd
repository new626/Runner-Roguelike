class_name AccountMenu
extends Control
## Anmeldung mit dem Runenturm-Konto. Neue Konten und vergessene Passwörter laufen über die Webseite.

signal closed

const WEBSITE := "https://play.runenturm.de"

@onready var _account: Account = get_node(Account.NODE)
@onready var _nick: LineEdit = %Nick
@onready var _password: LineEdit = %Password
@onready var _message: Label = %Message
@onready var _submit: Button = %Submit


func _ready() -> void:
	hide()
	_nick.text_submitted.connect(func(_text: String) -> void: _password.grab_focus())
	_password.text_submitted.connect(func(_text: String) -> void: _on_submit())
	_submit.pressed.connect(_on_submit)
	%Website.pressed.connect(OS.shell_open.bind(WEBSITE))
	%Back.pressed.connect(close)
	_account.changed.connect(_refresh)


func _unhandled_input(event: InputEvent) -> void:
	if visible and (event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"pause")):
		get_viewport().set_input_as_handled()
		close()


func open() -> void:
	_refresh()
	show()
	if _account.is_signed_in():
		%Back.grab_focus()
	elif _nick.text:
		_password.grab_focus()
	else:
		_nick.grab_focus()


func close() -> void:
	_password.clear()
	hide()
	closed.emit()


func _on_submit() -> void:
	if _submit.disabled:
		return
	_submit.disabled = true
	_message.text = "Einen Moment …"
	if _account.is_signed_in():
		await _account.sign_out()
	else:
		var error := await _account.sign_in(_nick.text.strip_edges(), _password.text)
		_password.clear()
		if error:
			_message.text = error
			if visible:
				_password.grab_focus()
		elif visible:
			%Back.grab_focus()
	_submit.disabled = false


func _refresh() -> void:
	var signed_in := _account.is_signed_in()
	for field: Control in [_nick, _password, %Website]:
		field.visible = not signed_in
	_submit.text = "Abmelden" if signed_in else "Anmelden"
	if signed_in:
		_message.text = "Angemeldet als %s.\nDein Fortschritt wird im Konto gespeichert." % _account.nick
	elif _account.is_expired():
		_nick.text = _account.nick
		_message.text = "Deine Anmeldung ist abgelaufen."
	else:
		_message.text = "Nick und Passwort wie in Runenturm."
