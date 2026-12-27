class_name GameSettings
## Einstellungen, die zwischen Starts erhalten bleiben.

const PATH := "user://settings.cfg"

static var hard_camera_cut := false


static func _static_init() -> void:
	var file := ConfigFile.new()
	if file.load(PATH) == OK:
		hard_camera_cut = file.get_value("camera", "hard_cut", false)


static func save() -> void:
	var file := ConfigFile.new()
	file.set_value("camera", "hard_cut", hard_camera_cut)
	file.save(PATH)
