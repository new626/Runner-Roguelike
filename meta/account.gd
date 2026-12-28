class_name Account
extends Node
## Runenturm-Konto (Autoload `Konto`): Anmeldung und Spielstand auf dem Server von Runenturm.
## Gegenstelle ist server/konto.py im Repo Runenturm2. Das Passwort wird nie gespeichert, nur das Token.
## Jedes Konto hat eine eigene Datei neben dem Spielstand ohne Konto, so überschreibt eine Anmeldung nichts.

signal changed

const NODE := ^"/root/Konto"
const SYNC_SECONDS := 5.0

var url := "https://runenturm.de/api"
var path := "user://account.cfg"
var nick := ""

var _token := ""
var _file := ConfigFile.new()
var _is_busy := false
## Erst holen, dann hochladen: Am Anfang und nach einem Konflikt weiß nur der Server den Stand.
var _is_pulled := false


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	load_session()
	var timer := Timer.new()
	timer.timeout.connect(sync)
	add_child(timer)
	timer.start(SYNC_SECONDS)
	sync()


func load_session() -> void:
	_file.clear()
	_file.load(path)
	nick = _file.get_value("session", "nick", "")
	_token = _file.get_value("session", "token", "")
	if nick:
		Progress.path = _progress_path()
		Progress.load_file()


func is_signed_in() -> bool:
	return _token != ""


## Nick bekannt, aber der Server nimmt die Anmeldung nicht mehr an (nach 90 Tagen oder neuem Passwort).
func is_expired() -> bool:
	return nick != "" and _token == ""


## Gibt die Fehlermeldung zurück, leer heißt angemeldet.
func sign_in(name_: String, password: String) -> String:
	var answer := await _request(HTTPClient.METHOD_POST, "/login", {"nick": name_, "pw": password})
	if answer.status != 200:
		return answer.data.get("error", "Server nicht erreichbar (Fehler %d)." % answer.get("result", 0))
	nick = answer.data.nick
	_token = answer.data.token
	_store_session()
	_is_pulled = false
	Progress.path = _progress_path()
	# Ohne eigene Datei bleibt der Stand ohne Konto stehen und zieht um, falls der Server noch keinen hat.
	if FileAccess.file_exists(Progress.path):
		Progress.load_file()
	await sync()
	changed.emit()
	return ""


func sign_out() -> void:
	while _is_busy:
		await get_tree().process_frame
	await sync()
	await _request(HTTPClient.METHOD_POST, "/logout", {})
	nick = ""
	_token = ""
	_store_session()
	Progress.path = Progress.DEFAULT_PATH
	Progress.load_file()
	changed.emit()


func sync() -> void:
	# Tests setzen eine andere Datei, die gehört nicht ins Konto.
	if _is_busy or not is_signed_in() or Progress.path != _progress_path():
		return
	_is_busy = true
	if not _is_pulled:
		await _pull()
	if _is_pulled and _is_dirty():
		await _push()
	_is_busy = false


func _pull() -> void:
	var answer := await _request(HTTPClient.METHOD_GET, "/save/noxaris")
	if answer.status != 200:
		_check_expired(answer.status)
		return
	var version := int(answer.data.ver)
	var data: Variant = answer.data.data
	if data is not Dictionary:
		_store_version(version, "")
		Progress.save()
	elif not FileAccess.file_exists(Progress.path) or (version != _version() and not _is_dirty()):
		Progress.apply(data)
		Progress.save()
		_store_version(version, _text())
	elif version != _version():
		Progress.merge(data)
		Progress.save()
		_store_version(version, "")
	_is_pulled = true


func _push() -> void:
	var text := _text()
	var answer := await _request(HTTPClient.METHOD_PUT, "/save/noxaris",
			{"data": Progress.to_data(), "ver": _version()})
	if answer.status == 200:
		_store_version(int(answer.data.ver), text)
	elif answer.status == 409:
		_is_pulled = false
	else:
		_check_expired(answer.status)


func _check_expired(status: int) -> void:
	if status == 401:
		_token = ""
		_store_session()
		changed.emit()


## Status 0 heißt nicht erreichbar, `result` ist dann der Wert aus HTTPRequest.Result.
func _request(method: HTTPClient.Method, route: String, body: Variant = null) -> Dictionary:
	var http := HTTPRequest.new()
	http.timeout = 10.0
	add_child(http)
	var headers := PackedStringArray(["Content-Type: application/json"])
	if _token:
		headers.append("Authorization: Bearer " + _token)
	var result := [HTTPRequest.RESULT_CANT_CONNECT, 0, [], PackedByteArray()]
	if http.request(url + route, headers, method, "" if body == null else JSON.stringify(body)) == OK:
		result = await http.request_completed
	http.queue_free()
	var data: Variant = JSON.parse_string(result[3].get_string_from_utf8()) if result[3] else null
	if result[0] != HTTPRequest.RESULT_SUCCESS or data is not Dictionary:
		push_warning("Konto: %s nicht erreichbar, Ergebnis %d, Status %d" % [route, result[0], result[1]])
		return {"status": 0, "data": {}, "result": result[0]}
	if result[1] != 200:
		push_warning("Konto: %s abgelehnt, Status %d: %s" % [route, result[1], data.get("error", "")])
	return {"status": result[1], "data": data}


func _progress_path() -> String:
	return "user://progress_%s.json" % nick.to_lower()


func _text() -> String:
	return JSON.stringify(Progress.to_data())


func _is_dirty() -> bool:
	return _text() != _file.get_value("saves", nick.to_lower() + "_synced", "")


func _version() -> int:
	return _file.get_value("saves", nick.to_lower() + "_version", 0)


func _store_version(version: int, synced: String) -> void:
	_file.set_value("saves", nick.to_lower() + "_version", version)
	_file.set_value("saves", nick.to_lower() + "_synced", synced)
	_file.save(path)


func _store_session() -> void:
	_file.set_value("session", "nick", nick)
	_file.set_value("session", "token", _token)
	_file.save(path)
