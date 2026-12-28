extends DachStueck
## Rutschen und Springen: hinter jedem Balken kommt gleich die nächste Lücke.

const WIDTH := 4.4


func length() -> float:
	return 52.0


func _ready() -> void:
	seed(23)
	_walkway(0.0, -13.5, 7.0)
	low_beam(-8.0, -10.5, 7.0, 6.0)
	_walkway(-18.5, -30.0, WIDTH)
	checkpoint(-20.0, WIDTH)
	low_beam(-24.0, -26.5, WIDTH, 6.0)
	_walkway(-36.0, -52.0, WIDTH)
	checkpoint(-37.0, WIDTH)
	low_beam(-41.0, -43.0, WIDTH, 6.0)
	low_beam(-47.0, -49.0, WIDTH, 6.0)


func _walkway(from: float, to: float, width: float) -> void:
	path(from, to, 0.0, 0.0, width)
	box(Vector3(width - 0.6, 28, from - to - 0.6), Vector3(0, -15, (from + to) * 0.5), stone_dark)
	torch(Vector3(-width * 0.5 + 0.3, 2.6, from - 3.5))
