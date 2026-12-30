class_name TorchLight
extends OmniLight3D
## Fackellicht: flackert, sprüht Funken und wirft Schatten, solange die Kamera in der Nähe ist.

var _energy := 0.0
var _time := randf() * 100.0


func _ready() -> void:
	_energy = light_energy
	shadow_enabled = true
	shadow_opacity = 0.85
	shadow_blur = 1.5
	distance_fade_enabled = true
	distance_fade_begin = 90.0
	distance_fade_length = 30.0
	distance_fade_shadow = 24.0
	add_child(preload("res://levels/burg/torch_sparks.tscn").instantiate())


func _process(delta: float) -> void:
	_time += delta
	light_energy = _energy * (1.0 + 0.10 * sin(_time * 9.0) * sin(_time * 5.3) + 0.06 * sin(_time * 17.0))
