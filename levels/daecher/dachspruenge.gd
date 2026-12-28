extends DachStueck
## Zum Warmlaufen: Sprünge von First zu First, der letzte ist nur mit Doppelsprung oder Dash zu schaffen.


func length() -> float:
	return 58.0


func _ready() -> void:
	seed(21)
	roof(5.0, -13.0)
	roof(-18.5, -28.0, 0.9, -1.2)
	roof(-34.5, -43.0, 0.0, 1.2)
	checkpoint(-36.0, 6.0)
	roof(-52.0, -58.0, 0.0, 0.0, 7.0)
	for side: float in [-1.0, 1.0]:
		torch(Vector3(side * 2.2, 1.2, 0.0))
		box(Vector3(0.4, 0.8, 0.4), Vector3(side * 2.2, 0.4, 0.0), stone_dark)
