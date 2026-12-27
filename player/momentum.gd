class_name Momentum
extends Node
## Schwung: Gelungene Moves machen die Figur ein wenig schneller. Es zählen weite
## Sprünge, Wandabsprünge, Rutschen unter etwas hindurch und besiegte Gegner.
## Ohne Nachschub klingt der Schwung ab, ein Treffer nimmt ihn ganz.

## So tief muss es unter der Absprunghöhe hinabgehen, damit ein Sprung zählt.
const GAP_DEPTH := 2.5

## Anteil über dem normalen Tempo, 0 bis stats.momentum_max.
var amount := 0.0

var _hold_left := 0.0
var _floor_height := 0.0
var _over_gap := false

@onready var _player: Player = owner


func _ready() -> void:
	_player.hurt.connect(func(_damage: int) -> void: reset())
	_player.respawned.connect(reset)


func _physics_process(delta: float) -> void:
	_hold_left -= delta
	if _hold_left <= 0.0:
		amount = move_toward(amount, 0.0, _player.stats.momentum_fade * delta)
	if _player.is_on_floor():
		if _over_gap:
			gain()
		_over_gap = false
		_floor_height = _player.global_position.y
	elif not _over_gap:
		_over_gap = not _player.has_ground_below(
				_player.global_position.y - _floor_height + GAP_DEPTH)


func gain() -> void:
	amount = minf(amount + _player.stats.momentum_step, _player.stats.momentum_max)
	_hold_left = _player.stats.momentum_hold


func reset() -> void:
	amount = 0.0
	_over_gap = false
	_floor_height = _player.global_position.y
