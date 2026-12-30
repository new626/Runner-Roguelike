class_name Hud
extends CanvasLayer

const STATE_NAMES := {
	&"Ground": "Boden", &"Air": "Luft", &"Dash": "Dash",
	&"Attack": "Angriff", &"LevelTurn": "Ebenenwechsel",
	&"WallRun": "Wallrun", &"Hurt": "Getroffen", &"Slide": "Rutschen",
	&"Wake": "Aufwachen",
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
@onready var _shards: Label = $Shards
@onready var _fade: ColorRect = $Fade


func _process(delta: float) -> void:
	_combo_left -= delta
	if _combo_left <= 0.0:
		_hits = 0
	_combo.text = "%d Treffer" % _hits if _hits > 0 else ""
	_shards.text = "Runensplitter  %d" % Progress.shards
	if player:
		_health.max_value = player.max_health
		_health.value = player.health
		_weapon.text = player.weapon.display_name
		_status.text = "%s   %.1f m/s%s%s\nKamera: %s" % [
			STATE_NAMES[player.state.name], player.horizontal_speed(),
			"   Schwung +%d %%" % roundi(player.momentum.amount * 100.0) if player.momentum.amount >= 0.005 else "",
			"   UNVERWUNDBAR" if player.is_invulnerable() else "",
			"harter Schnitt" if GameSettings.hard_camera_cut else "weiche Drehung",
		]
		_status.text += "\n%d Bilder/s" % Engine.get_frames_per_second()
		if world_bend:
			_status.text += "\nF4  Welt gebogen: " + world_bend.mode_name()


func add_hit() -> void:
	_hits += 1
	_combo_left = COMBO_TIMEOUT


func toggle_help() -> void:
	_help.visible = not _help.visible


## Schwarzblende: 1 = schwarz, 0 = Bild frei. Neue Szenen beginnen schwarz.
func fade(to: float, duration: float, delay := 0.0) -> Tween:
	var tween := create_tween()
	tween.tween_property(_fade, "color:a", to, duration).set_delay(delay)
	return tween


func show_message(text: String) -> void:
	_message.text = text
