extends Node3D
## Verdrahtet Figur, Kamera, Ebenen, HUD und Pausenmenü.

const PAUSE_MENU := preload("res://ui/pause_menu.tscn")
const TITLE := "res://ui/title.tscn"

## Dorthin führen Tod, Neustart und jedes Ziel ohne eigene `next_scene`. Leer = es geht am Checkpoint weiter.
@export_file("*.tscn") var home_scene := ""

var _checkpoint: Checkpoint
var _is_leaving := false

@onready var player: Player = $Player
@onready var camera_rig: CameraRig = $CameraRig
@onready var hud: Hud = $Hud
@onready var _world_bend: WorldBend = get_node_or_null("Weltbiegung")


func _ready() -> void:
	player.camera_rig = camera_rig
	camera_rig.target = player
	hud.player = player
	if _world_bend:
		_world_bend.target = player
		hud.world_bend = _world_bend
	player.hit_landed.connect(_on_hit_landed)
	player.hurt.connect(func(_damage: int) -> void: camera_rig.shake(0.35))
	player.weapon_changed.connect(func(weapon: WeaponData) -> void: Progress.choose_weapon(player.weapons.find(weapon)))
	player.died.connect(_on_died)
	for enemy: Node in get_tree().get_nodes_in_group(&"lock_on"):
		if enemy is MeleeEnemy:
			# Nach einem Sturz stehen Gegner wieder auf. Splitter gibt es trotzdem nur einmal.
			enemy.died.connect(Progress.add_shards.bind(enemy.stats.shards), CONNECT_ONE_SHOT)
			enemy.died.connect(func() -> void: player.heal(Progress.bonus(&"harvest")))
	for checkpoint: Checkpoint in get_tree().get_nodes_in_group(&"checkpoints"):
		checkpoint.reached.connect(func(reached: Checkpoint) -> void: _checkpoint = reached)
	for transition: LevelTransition in get_tree().get_nodes_in_group(&"transitions"):
		transition.entered.connect(_on_transition_entered)
	for goal: Goal in get_tree().get_nodes_in_group(&"goals"):
		goal.reached.connect(_on_goal_reached.bind(goal))
	var pause: PauseMenu = PAUSE_MENU.instantiate()
	pause.has_home = home_scene != ""
	pause.home_chosen.connect(func() -> void: _leave_to(home_scene))
	pause.title_chosen.connect(_leave_to.bind(TITLE))
	add_child(pause)
	restart()
	hud.fade(0.0, 0.8)


func _physics_process(_delta: float) -> void:
	if camera_rig.is_turning or _is_leaving:
		return
	if player.global_position.y < _checkpoint.global_position.y - _checkpoint.max_fall:
		_respawn()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"restart"):
		if home_scene:
			_leave_to(home_scene)
		else:
			restart()
	elif event.is_action_pressed(&"toggle_help"):
		hud.toggle_help()
	elif event.is_action_pressed(&"toggle_hitbox"):
		player.hitbox.show_debug = not player.hitbox.show_debug
	elif event.is_action_pressed(&"toggle_world_bend") and _world_bend:
		_world_bend.next_mode()
	elif event.is_action_pressed(&"toggle_camera_cut"):
		GameSettings.hard_camera_cut = not GameSettings.hard_camera_cut
		GameSettings.save()
	elif event is InputEventKey and event.is_pressed() and event.keycode in [KEY_1, KEY_2, KEY_3]:
		start_at(event.keycode - KEY_0)


func restart() -> void:
	start_at(1)


func start_at(level: int) -> void:
	var start: Checkpoint = get_node_or_null("Ebene%d/Start" % level)
	if not start:
		return
	_checkpoint = start
	hud.show_message("")
	_respawn()


func _respawn() -> void:
	player.respawn(_checkpoint.global_transform)
	camera_rig.snap_to_target(_checkpoint.global_rotation.y)
	if _checkpoint.wakes_up:
		player.change_state(&"Wake")


func _on_died() -> void:
	if home_scene:
		_leave_to(home_scene)
	else:
		_respawn()


func _on_goal_reached(goal: Goal) -> void:
	if _is_leaving:
		return
	hud.show_message(goal.message)
	var next := goal.next_scene if goal.next_scene else home_scene
	if next:
		_leave_to(next, 1.5 if goal.message else 0.0)


func _leave_to(scene: String, delay := 0.0) -> void:
	if _is_leaving:
		return
	_is_leaving = true
	await hud.fade(1.0, 0.4, delay).finished
	get_tree().change_scene_to_file(scene)


func _on_transition_entered(turn_degrees: int) -> void:
	if camera_rig.is_turning:
		return
	# Reihenfolge wichtig: Die Figur merkt sich ihr Tempo vor der Drehung.
	player.begin_level_turn()
	camera_rig.turn(deg_to_rad(turn_degrees), GameSettings.hard_camera_cut)


func _on_hit_landed(attack: AttackData) -> void:
	camera_rig.shake(attack.screen_shake)
	hud.add_hit()
