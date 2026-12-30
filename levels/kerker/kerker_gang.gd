class_name KerkerGang
extends BurgParts
## Gang im Kerker, läuft nach -Z. Am Ende ein Schacht, der nach links, nach rechts
## oder zurück (unter dem Gang hindurch) in den nächsten führt, oder das Ziel.

const WIDTH := 7.0
const HEIGHT := 8.0
const DROP := 16.0
## Der nächste Gang liegt mittig zur Schachttiefe. Dort kommt an, wer einfach geradeaus läuft.
const SHAFT_WIDTH := 14.0
const SHAFT_DEPTH := 13.0

@export var length := 30.0
@export_enum("Ziel:0", "Links:90", "Rechts:-90", "Zurück:180") var turn_degrees := 0


func _ready() -> void:
	_corridor()
	if turn_degrees == 0:
		_end()
	else:
		_shaft()


## Eingang des nächsten Gangs.
func exit_transform() -> Transform3D:
	if turn_degrees == 180:
		return Transform3D(Basis(Vector3.UP, PI), Vector3(0, -DROP, -length))
	return Transform3D(Basis(Vector3.UP, deg_to_rad(turn_degrees)),
			Vector3(_side() * SHAFT_WIDTH * 0.5, -DROP, -length - SHAFT_DEPTH * 0.5))


## -1 links, 1 rechts, 0 zurück.
func _side() -> float:
	return 0.0 if turn_degrees == 180 else -signf(turn_degrees)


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
	BurgMist.ground(self, Vector2(WIDTH, length), Vector3(0, 0, middle), 0.3)


func _shaft() -> void:
	var middle := -length - SHAFT_DEPTH * 0.5
	var tall := DROP + HEIGHT
	var high := (HEIGHT - DROP) * 0.5
	var side := _side()
	box(Vector3(SHAFT_WIDTH, 1, SHAFT_DEPTH), Vector3(0, -DROP - 0.5, middle), stone, true)
	box(Vector3(SHAFT_WIDTH + 2, 1, SHAFT_DEPTH + 2), Vector3(0, HEIGHT + 0.5, middle), stone_dark, true)
	box(Vector3(SHAFT_WIDTH, tall, 1), Vector3(0, high, -length - SHAFT_DEPTH - 0.5), stone, true)
	for edge: float in [-1.0, 1.0]:
		var x := edge * (SHAFT_WIDTH + 1) * 0.5
		if edge == side:
			_exit_wall(Vector3(x, -DROP, middle), SHAFT_DEPTH, PI * 0.5)
		else:
			box(Vector3(1, tall, SHAFT_DEPTH), Vector3(x, high, middle), stone, true)
	# Unter und neben dem Gang, aus dem man kommt.
	if turn_degrees == 180:
		_exit_wall(Vector3(0, -DROP, -length + 0.5), SHAFT_WIDTH, 0.0)
	else:
		box(Vector3(SHAFT_WIDTH, DROP - 1, 1), Vector3(0, -DROP * 0.5 - 0.5, -length + 0.5), stone, true)
	var beside := (SHAFT_WIDTH - WIDTH) * 0.5
	for edge: float in [-1.0, 1.0]:
		box(Vector3(beside, HEIGHT + 1, 1), Vector3(edge * (WIDTH + beside) * 0.5, HEIGHT * 0.5 - 0.5, -length + 0.5), stone, true)
	rune_band(Vector3(-3.2, 0.02, -length + 0.25), Vector3(3.2, 0.02, -length + 0.25), Vector3.BACK, 0.62)
	for k in 3:
		_chevron(Vector3((k - 1) * 2.2, 3.2, -length - SHAFT_DEPTH + 0.06), Vector2(side, 0.0 if side else -1.0).angle())
	light(Vector3(0, 3.2, -length - SHAFT_DEPTH + 1.5), RUNE_GREEN, 1.4, 10.0)
	light(Vector3(side * 4.0, -DROP + 4.0, middle), RUNE_GREEN, 1.4, 12.0)

	BurgMist.fall_line(self, Vector3(-3.4, -0.9, -length), Vector3(3.4, -0.9, -length), Vector3.FORWARD, DROP - 1.5)
	BurgMist.ground(self, Vector2(SHAFT_WIDTH, SHAFT_DEPTH), Vector3(0, -DROP, middle), 0.4)

	var transition := LevelTransition.new()
	transition.turn_degrees = turn_degrees
	trigger(transition, Vector3(SHAFT_WIDTH, 4, SHAFT_DEPTH), Vector3(0, -3, middle))
	var landing := Checkpoint.new()
	landing.rotation.y = deg_to_rad(turn_degrees)
	trigger(landing, Vector3(SHAFT_WIDTH, DROP - 4, SHAFT_WIDTH), Vector3(0, -DROP + 0.05, middle), DROP * 0.5 - 2)


func _end() -> void:
	box(Vector3(WIDTH, HEIGHT, 1), Vector3(0, HEIGHT * 0.5, -length - 0.5), stone, true)
	arch_frame(Vector2(3.4, 5.4), 0.6, 0.9, Vector3(0, 0, -length), stone_dark)
	slab(arch(3.4, 5.4), 0.1, Vector3(0, 0, -length + 0.08), glow(Color(0.02, 0.32, 0.10), 1.0))
	var goal := Goal.new()
	goal.message = "Der Kerker liegt hinter dir"
	trigger(goal, Vector3(WIDTH, 4, 2), Vector3(0, 2, -length + 1))


## Wand mit Öffnung zum nächsten Gang. at liegt unten in der Mitte.
func _exit_wall(at: Vector3, wide: float, turn: float) -> void:
	var basis_y := Basis(Vector3.UP, turn)
	var pier := (wide - WIDTH) * 0.5
	var top := DROP - 1 if turn_degrees == 180 else DROP + HEIGHT
	for part: Array in [[Vector3(wide, top - HEIGHT, 1), Vector3(0, (top + HEIGHT) * 0.5, 0)],
			[Vector3(pier, HEIGHT, 1), Vector3((WIDTH + pier) * 0.5, HEIGHT * 0.5, 0)],
			[Vector3(pier, HEIGHT, 1), Vector3(-(WIDTH + pier) * 0.5, HEIGHT * 0.5, 0)]]:
		var size: Vector3 = part[0]
		# Nur Vierteldrehungen, deshalb reicht es, die Maße zu tauschen.
		box(Vector3(size.z, size.y, size.x) if turn else size, at + basis_y * part[1], stone, true)
	arch_frame(Vector2(WIDTH - 0.6, HEIGHT - 0.6), 0.5, 1.4, at, stone_dark, turn)


## Leuchtender Winkel an der Rückwand. Zeigt, wohin der Schacht führt.
func _chevron(at: Vector3, angle: float) -> void:
	for half: float in [-1.0, 1.0]:
		var bar := box(Vector3(1.7, 0.28, 0.08), at + Vector3(0, half * 0.55, 0).rotated(Vector3.BACK, angle), glow(RUNE_GREEN, 1.7))
		bar.rotation.z = angle - half * PI * 0.25
