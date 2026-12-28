extends SceneTree
## Runenturm-Konto gegen den echten Server aus dem Repo Runenturm2, lokal gestartet, nie gegen runenturm.de:
## KONTO_DB=/tmp/konto_test/konto.db python3 ../runenturm2/server/konto.py serve
## godot --headless --path . --script tests/run_account_test.gd  (ohne --fixed-fps, das Netz braucht echte Zeit)

const URL := "http://127.0.0.1:8090/api"
const PASSWORD := "geheim123"

var failures := 0
var _nick := "Test%d" % (randi() % 1000000)
var _paths: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	# Der Stand ohne Konto ist hier die echte Datei: nur im Speicher ändern, nie speichern.
	Progress.apply({"shards": 7.0, "runes": {"life": 1.0}})
	var pc := _device("pc")
	var made: Dictionary = await pc._request(HTTPClient.METHOD_POST, "/register", {"nick": _nick, "pw": PASSWORD})
	if made.status != 200:
		print("FEHLER  Kein Test-Server unter %s: %s" % [URL, made])
		quit(1)
		return

	_check("Falsches Passwort wird erklärt", await pc.sign_in(_nick, "falsch") == "Nick oder Passwort falsch." and not pc.is_signed_in())
	_check("Anmelden klappt, Groß und Klein egal", await pc.sign_in(_nick.to_upper(), PASSWORD) == "" and pc.nick == _nick)
	_check("Bisheriger Fortschritt zieht ins leere Konto um", (await _server(pc)).shards == 7.0)
	Progress.add_shards(3)
	await pc.sync()
	_check("Neue Splitter landen im Konto", (await _server(pc)).shards == 10.0)
	var file := FileAccess.get_file_as_string(pc.path)
	_check("Passwort steht nicht in der Datei", file.contains(_nick) and not file.contains(PASSWORD))

	# Zweites Gerät: eigene Anmeldung, noch keine Datei für dieses Konto.
	var pc_save := FileAccess.get_file_as_string(Progress.path)
	DirAccess.remove_absolute(Progress.path)
	Progress.apply({"shards": 99.0})
	var laptop := _device("laptop")
	await laptop.sign_in(_nick, PASSWORD)
	_check("Zweites Gerät bekommt den Stand aus dem Konto", Progress.shards == 10 and Progress.levels[&"life"] == 1)
	Progress.levels[&"blade"] = 2
	Progress.add_shards(-8)
	await laptop.sync()

	# Zurück am PC, der inzwischen ohne Netz weitergespielt hat.
	FileAccess.open(Progress.path, FileAccess.WRITE).store_string(pc_save)
	Progress.load_file()
	Progress.add_shards(5)
	await pc.sync()
	await pc.sync()
	var merged: Dictionary = await _server(pc)
	_check("Beide Geräte zugleich: nichts geht verloren", merged.shards == 15.0 and merged.runes.blade == 2.0 and merged.runes.life == 1.0)

	pc.queue_free()
	var again := _device("pc")
	while again._is_busy:
		await process_frame
	_check("Anmeldung überlebt den Neustart", again.is_signed_in() and again.nick == _nick and Progress.shards == 15)
	again.url = "http://127.0.0.1:9/api"
	Progress.add_shards(1)
	await again.sync()
	_check("Ohne Server geht das Spiel weiter", again.is_signed_in() and Progress.shards == 16)
	again.url = URL
	await again.sync()
	_check("Danach wird nachgeholt", (await _server(again)).shards == 16.0)

	await again._request(HTTPClient.METHOD_POST, "/logout", {})
	Progress.add_shards(1)
	await again.sync()
	_check("Abgelaufene Anmeldung behält den Fortschritt", again.is_expired() and Progress.shards == 17)
	await again.sign_in(_nick, PASSWORD)
	_check("Neu anmelden lädt ihn hoch", (await _server(again)).shards == 17.0)
	_paths.append(Progress.path)
	await again.sign_out()
	_check("Abmelden kehrt zum Stand ohne Konto zurück", not again.is_signed_in() and Progress.path == Progress.DEFAULT_PATH)

	for path in _paths:
		DirAccess.remove_absolute(path)
	print("%d Fehler" % failures if failures else "Alle Tests bestanden")
	quit(1 if failures else 0)


func _device(id: String) -> Account:
	var account := Account.new()
	account.url = URL
	account.path = "user://test_account_%s.cfg" % id
	_paths.append(account.path)
	root.add_child(account)
	return account


func _server(account: Account) -> Dictionary:
	return (await account._request(HTTPClient.METHOD_GET, "/save/noxaris")).data.data


func _check(label: String, passed: bool) -> void:
	print(("ok      " if passed else "FEHLER  ") + label)
	if not passed:
		failures += 1
