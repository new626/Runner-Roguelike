extends DachStueck
## Unten im Zickzack um die Mauern, oben geradeaus über Balken und Wand. Wer oben danebentritt, fällt auf den unteren Weg.

const WIDTH := 10.0
const HALF := WIDTH * 0.5
## Höher als ein Doppelsprung aus dem Stand vom Boden, zu schaffen von der Rampe aus.
const UPPER := 4.2
const UPPER_X := 3.0


func length() -> float:
	return 80.0


func _ready() -> void:
	seed(24)
	roof(0.0, -54.0, 0.0, 0.0, WIDTH)
	for side: float in [-1.0, 1.0]:
		box(Vector3(0.5, 0.9, 54.0), Vector3(side * (HALF + 0.1), 0.45, -27.0), stone_dark, true)
	_lower_way()
	_upper_way()
	checkpoint(-51.5, WIDTH)
	roof(-60.0, -80.0, 0.0, 0.0, WIDTH)
	_goal()


func _lower_way() -> void:
	var gap := 3.2
	for k in 4:
		var side := 1.0 if k % 2 else -1.0
		_barrier(Vector3(WIDTH - gap, UPPER, 1.0), Vector3(side * gap * 0.5, UPPER * 0.5, -14.0 - k * 4.3))
	_barrier(Vector3(WIDTH - gap, UPPER, 1.0), Vector3(-gap * 0.5, UPPER * 0.5, -34.0))
	low_beam(-40.5, -42.5, WIDTH, UPPER)
	_barrier(Vector3(WIDTH - gap, UPPER, 1.0), Vector3(gap * 0.5, UPPER * 0.5, -48.0))


func _barrier(size: Vector3, at: Vector3) -> void:
	size.y -= 0.1 # sonst flimmert die Oberkante unter den Balken
	box(size, at, stone_dark, true)
	torch(at + Vector3(-signf(at.x) * (size.x * 0.5 - 0.4), 0.4, 0.75))


func _upper_way() -> void:
	# Rampe, dann der Einstieg mit Doppelsprung.
	var ramp := slab(PackedVector2Array([Vector2(0, 0), Vector2(4.5, 0), Vector2(4.5, 1.5)]), 3.0, Vector3(UPPER_X, 0, -2.5), stone, PI * 0.5)
	ramp.create_convex_collision()
	rune_band(Vector3(UPPER_X - 1.3, 1.46, -6.85), Vector3(UPPER_X + 1.3, 1.46, -6.85), Vector3.BACK, 0.5)
	_beam(-12.0, -19.0, 3.0)
	_beam(-24.4, -29.0, 1.6)
	# Wand am Rand, sie überbrückt die Lücke zwischen den Balken.
	box(Vector3(2.5, 60, 18.5), Vector3(HALF + 1.6, -19.0, -36.25), stone, true)
	box(Vector3(0.12, 5.0, 17.7), Vector3(HALF + 0.35, 7.4, -36.25), stone_light)
	box(Vector3(3.1, 0.5, 19.1), Vector3(HALF + 1.6, 11.0, -36.25), stone_dark)
	rune_band(Vector3(HALF + 0.26, UPPER + 0.9, -27.6), Vector3(HALF + 0.26, UPPER + 0.9, -44.9), Vector3.UP, 0.85)
	light(Vector3(HALF - 0.5, UPPER + 1.5, -36.0), RUNE_GREEN, 1.5, 9.0)
	_beam(-46.0, -53.5, 2.2)


## Balken des oberen Wegs, getragen von den Mauern darunter.
func _beam(from: float, to: float, width: float) -> void:
	path(from, to, UPPER, UPPER_X, width)


func _goal() -> void:
	var z := -76.0
	arch_wall(Vector3(WIDTH, 9.0, 1.2), Vector2(4.0, 6.0), Vector3(0, 0, z), stone)
	arch_frame(Vector2(4.0, 6.0), 0.6, 1.8, Vector3(0, 0, z), stone_dark)
	slab(arch(4.0, 6.0), 0.1, Vector3(0, 0, z), glow(Color(0.02, 0.32, 0.10), 1.0))
	rune_band(Vector3(-3.0, 7.6, z + 0.63), Vector3(3.0, 7.6, z + 0.63), Vector3.UP, 0.8)
	blocker(Vector3(WIDTH, 9.0, 0.6), Vector3(0, 4.5, z - 0.4))
	for side: float in [-1.0, 1.0]:
		tower(Vector3(side * 7.0, -50, z), 2.4, 64, 11)
		torch(Vector3(side * 2.9, 3.0, z + 1.0))
	var goal := Goal.new()
	goal.message = "Die Dächer liegen hinter dir"
	trigger(goal, Vector3(WIDTH, 5, 2.0), Vector3(0, 2.5, z + 1.4))
