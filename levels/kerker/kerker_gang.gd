class_name KerkerGang
extends BurgParts
## Gang im Kerker, läuft nach -Z. Am Ende ein Schacht, der nach links oder rechts
## in den nächsten Gang abbiegt, oder das Ziel.

const WIDTH := 7.0
const HEIGHT := 8.0
const DROP := 16.0
## Der nächste Gang liegt mittig zur Schachttiefe. Dort kommt an, wer einfach geradeaus läuft.
const SHAFT_WIDTH := 14.0
const SHAFT_DEPTH := 13.0

@export var length := 30.0
@export_enum("Ziel:0", "Links:90", "Rechts:-90") var turn_degrees := 0


func _ready() -> void:
	_corridor()
	if turn_degrees == 0:
		_end()
	else:
		_shaft()


## Eingang des nächsten Gangs.
func exit_transform() -> Transform3D:
	return Transform3D(Basis(Vector3.UP, deg_to_rad(turn_degrees)),
			Vector3(_side() * SHAFT_WIDTH * 0.5, -DROP, -length - SHAFT_DEPTH * 0.5))


## -1 links, 1 rechts.
func _side() -> float:
	return -signf(turn_degrees)


func _corridor() -> void:
	var middle := -length * 0.5
	box(Vector3(WIDTH, 1, length), Vector3(0, -0.5, middle), stone, true)
	box(Vector3(WIDTH + 2, 1, length), Vector3(0, HEIGHT + 0.5, middle), stone_dark, true)
	for side: float in [-1.0, 1.0]:
		box(Vector3(1, HEIGHT, length), Vector3(side * (WIDTH + 1) * 0.5, HEIGHT * 0.5, middle), stone, true)
		var z := -3.0
		while z > -length + 1.0:
			box(Vector3(0.5, HEIGHT, 0.9), Vector3(side * (WIDTH * 0.5 - 0.2), HEIGHT * 0.5, z), stone_dark)
			torch(Vector3(side * (WIDTH * 0.5 - 0.7), 3.0, z))
			z -= 9.0


func _shaft() -> void:
	var middle := -length - SHAFT_DEPTH * 0.5
	var tall := DROP + HEIGHT
	var high := (HEIGHT - DROP) * 0.5
	var side := _side()
	box(Vector3(SHAFT_WIDTH, 1, SHAFT_DEPTH), Vector3(0, -DROP - 0.5, middle), stone, true)
	box(Vector3(SHAFT_WIDTH + 2, 1, SHAFT_DEPTH + 2), Vector3(0, HEIGHT + 0.5, middle), stone_dark, true)
	box(Vector3(SHAFT_WIDTH, tall, 1), Vector3(0, high, -length - SHAFT_DEPTH - 0.5), stone, true)
	box(Vector3(1, tall, SHAFT_DEPTH), Vector3(-side * (SHAFT_WIDTH + 1) * 0.5, high, middle), stone, true)
	# Unter und neben dem Gang, aus dem man kommt.
	box(Vector3(SHAFT_WIDTH, DROP - 1, 1), Vector3(0, -DROP * 0.5 - 0.5, -length + 0.5), stone, true)
	var beside := (SHAFT_WIDTH - WIDTH) * 0.5
	for edge: float in [-1.0, 1.0]:
		box(Vector3(beside, HEIGHT + 1, 1), Vector3(edge * (WIDTH + beside) * 0.5, HEIGHT * 0.5 - 0.5, -length + 0.5), stone, true)
	# Wand mit Öffnung zum nächsten Gang.
	var x := side * (SHAFT_WIDTH + 1) * 0.5
	box(Vector3(1, DROP, SHAFT_DEPTH), Vector3(x, 0, middle), stone, true)
	var pier := (SHAFT_DEPTH - WIDTH) * 0.5
	for edge: float in [-1.0, 1.0]:
		box(Vector3(1, HEIGHT, pier), Vector3(x, -DROP + HEIGHT * 0.5, middle + edge * (WIDTH + pier) * 0.5), stone, true)
	arch_frame(Vector2(WIDTH - 0.6, HEIGHT - 0.6), 0.5, 0.6, Vector3(x - side * 0.7, -DROP, middle), stone_dark, PI * 0.5)

	rune_band(Vector3(-3.2, 0.02, -length + 0.25), Vector3(3.2, 0.02, -length + 0.25), Vector3.BACK, 0.62)
	for k in 3:
		_chevron(Vector3(side * (k - 1) * 2.2, 3.2, -length - SHAFT_DEPTH + 0.06), side)
	_light(Vector3(0, 3.2, -length - SHAFT_DEPTH + 1.5), 10.0)
	_light(Vector3(side * 4.0, -DROP + 4.0, middle), 12.0)

	var transition := LevelTransition.new()
	transition.turn_degrees = turn_degrees
	_area(transition, Vector3(SHAFT_WIDTH, 4, SHAFT_DEPTH), Vector3(0, -3, middle))
	var landing := Checkpoint.new()
	landing.rotation.y = deg_to_rad(turn_degrees)
	_area(landing, Vector3(SHAFT_WIDTH, DROP - 4, SHAFT_WIDTH), Vector3(0, -DROP + 0.05, middle), DROP * 0.5 - 2)


func _end() -> void:
	box(Vector3(WIDTH, HEIGHT, 1), Vector3(0, HEIGHT * 0.5, -length - 0.5), stone, true)
	arch_frame(Vector2(3.4, 5.4), 0.6, 0.9, Vector3(0, 0, -length), stone_dark)
	slab(arch(3.4, 5.4), 0.1, Vector3(0, 0, -length + 0.08), glow(Color(0.02, 0.32, 0.10), 1.0))
	_area(Goal.new(), Vector3(WIDTH, 4, 2), Vector3(0, 2, -length + 1))


## Leuchtender Winkel an der Rückwand. Zeigt, wohin der Schacht abbiegt.
func _chevron(at: Vector3, side: float) -> void:
	for half: float in [-1.0, 1.0]:
		var bar := box(Vector3(1.7, 0.28, 0.08), at + Vector3(0, half * 0.55, 0), glow(RUNE_GREEN, 1.7))
		bar.rotation.z = -side * half * PI * 0.25


func _light(at: Vector3, reach: float) -> void:
	var light := OmniLight3D.new()
	light.position = at
	light.light_color = RUNE_GREEN
	light.light_energy = 1.4
	light.omni_range = reach
	add_child(light)


func _area(area: Area3D, size: Vector3, at: Vector3, lift := 0.0) -> void:
	area.collision_layer = 0
	area.collision_mask = 2
	area.position = at
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = size
	shape.position.y = lift
	area.add_child(shape)
	add_child(area)
