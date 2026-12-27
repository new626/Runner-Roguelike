class_name WorldBend
extends Node
## Biegt die sichtbare Welt um die Figur: hoch wie ein Halo-Ring, hinunter oder gar nicht. Taste F4.
## Rechnung wie in shaders/world_bend.gdshaderinc. Lichter der Gruppe "bend_lights" wandern mit.

const NAMES: Array[String] = ["hoch (Halo-Ring)", "runter", "aus"]
const CHANGE_TIME := 0.8

## Radius der Biegung nach oben und nach unten. Kleiner = stärker.
@export var radius_up := 120.0
@export var radius_down := 140.0
## Bis zu diesem Abstand bleibt alles flach, damit Sprünge und Kämpfe einschätzbar sind.
@export var start := 28.0

var target: Node3D
var mode := 0

var _bend := 0.0
var _center := Vector3.ZERO
var _lights: Dictionary[Light3D, Vector3] = {}


func _ready() -> void:
	_bend = _goal()
	RenderingServer.global_shader_parameter_set(&"bend_start", start)


func _exit_tree() -> void:
	RenderingServer.global_shader_parameter_set(&"bend", 0.0)


func next_mode() -> void:
	mode = (mode + 1) % NAMES.size()
	create_tween().tween_property(self, "_bend", _goal(), CHANGE_TIME).set_trans(Tween.TRANS_SINE)


func mode_name() -> String:
	return NAMES[mode]


## Wo ein Punkt der flachen Welt zu sehen ist.
func bend_point(p: Vector3) -> Vector3:
	var away := Vector2(p.x - _center.x, p.z - _center.z)
	var dist := away.length()
	if absf(_bend) < 0.00001 or dist <= start:
		return p
	var radius := 1.0 / _bend
	var angle := minf((dist - start) * absf(_bend), 1.9) * signf(_bend)
	var inner := radius - (p.y - _center.y)
	away *= (start + inner * sin(angle)) / dist
	return Vector3(_center.x + away.x, _center.y + radius - inner * cos(angle), _center.z + away.y)


func _process(delta: float) -> void:
	if not target:
		return
	var at := target.get_global_transform_interpolated().origin
	# Die Höhe folgt träge, sonst wippt die Ferne bei jedem Sprung.
	at.y = at.y if absf(at.y - _center.y) > 12.0 else lerpf(_center.y, at.y, 1.0 - exp(-2.0 * delta))
	_center = at
	RenderingServer.global_shader_parameter_set(&"bend_center", _center)
	RenderingServer.global_shader_parameter_set(&"bend", _bend)
	for light: Light3D in get_tree().get_nodes_in_group(&"bend_lights"):
		if light not in _lights:
			_lights[light] = light.global_position
			light.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		light.global_position = bend_point(_lights[light])


func _goal() -> float:
	return [1.0 / radius_up, -1.0 / radius_down, 0.0][mode]
