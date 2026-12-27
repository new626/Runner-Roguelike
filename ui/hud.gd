class_name Hud
extends CanvasLayer

const STATE_NAMES := {
	&"Ground": "Boden", &"Air": "Luft", &"Dash": "Dash",
	&"Attack": "Angriff", &"LevelTurn": "Ebenenwechsel",
	&"WallRun": "Wallrun", &"Hurt": "Getroffen", &"Slide": "Rutschen",
}
const COMBO_TIMEOUT := 1.5

var player: Player
var world_bend: WorldBend

var _hits := 0
var _combo_left := 0.0

@onready var _status: Label = $Status
@onready var _combo: Label = $Combo
@onready var _health: ProgressBar = $Health
@onready var _help: Label = $Help
@onready var _weapon: Label = $Weapon
@onready var _message: Label = $Message


func _process(delta: float) -> void:
	_combo_left -= delta
	if _combo_left <= 0.0:
		_hits = 0
	_combo.text = "%d Treffer" % _hits if _hits > 0 else ""
	if player:
		_health.value = player.health
		_weapon.text = player.weapon.display_name
		_status.text = "%s   %.1f m/s%s%s\nKamera: %s" % [
			STATE_NAMES[player.state.name], player.horizontal_speed(),
			"   Schwung +%d %%" % roundi(player.momentum.amount * 100.0) if player.momentum.amount >= 0.005 else "",
			"   UNVERWUNDBAR" if player.is_invulnerable() else "",
			"harter Schnitt" if GameSettings.hard_camera_cut else "weiche Drehung",
		]
		if world_bend:
			_status.text += "\nF4  Welt gebogen: " + world_bend.mode_name()


func add_hit() -> void:
	_hits += 1
	_combo_left = COMBO_TIMEOUT


func toggle_help() -> void:
	_help.visible = not _help.visible


func show_message(text: String) -> void:
	_message.text = text
