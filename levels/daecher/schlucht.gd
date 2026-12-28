extends DachStueck
## Wallrun-Kette über dem Abgrund: rechts, links, rechts. Die Rutschgasse läuft unten durch dieselbe Schlucht zurück.

const FACE := 2.25


func length() -> float:
	return 66.0


func _ready() -> void:
	seed(22)
	# Die Brücke steht auf dem Turm der unteren Ebene.
	path(0.0, -21.0)
	for side: float in [-1.0, 1.0]:
		box(Vector3(0.45, 0.8, 19.0), Vector3(side * 2.4, 0.4, -9.5), stone_dark, true)
	arch_wall(Vector3(21.0, 6.6, 4.0), Vector2(5.0, 5.4), Vector3(0, -7.4, -10.5), stone_dark, PI * 0.5)
	checkpoint(-12.0, 5.0)
	run_wall(-21.5, -35.0, 1.0, FACE, -62.0, 9.0)
	run_wall(-31.0, -46.5, -1.0, FACE, -62.0, 11.0)
	run_wall(-41.5, -57.0, 1.0, FACE, -62.0, 13.0)
	path(-59.0, -66.0, 0.0, 0.0, 7.0)
	# Zwei Pfeiler tragen die Plattform, unten bleibt der Weg frei.
	for side: float in [-1.0, 1.0]:
		box(Vector3(1.4, 60, 6.0), Vector3(side * 4.3, -31, -62.5), stone)
