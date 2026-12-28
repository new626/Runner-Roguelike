class_name GameSettings
## Einstellungen, die zwischen Starts erhalten bleiben.

## Tests setzen hier eine eigene Datei.
static var path := "user://settings.cfg"

static var hard_camera_cut := false
static var fullscreen := false


static func _static_init() -> void:
	var file := ConfigFile.new()
	if file.load(path) == OK:
		hard_camera_cut = file.get_value("camera", "hard_cut", false)
		fullscreen = file.get_value("display", "fullscreen", false)


static func save() -> void:
	var file := ConfigFile.new()
	file.set_value("camera", "hard_cut", hard_camera_cut)
	file.set_value("display", "fullscreen", fullscreen)
	file.save(path)


static func apply_window() -> void:
	DisplayServer.window_set_mode(
			DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)
