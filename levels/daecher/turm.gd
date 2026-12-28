extends KerkerGang
## Turm zwischen zwei Dachstücken: derselbe Schacht wie im Kerker, von außen als Turm verkleidet.

## Aus, wenn auf dem Turm eine Brücke steht.
@export var spire := true


func _ready() -> void:
	super()
	seed(25)
	arch_frame(Vector2(WIDTH - 0.6, HEIGHT - 0.6), 0.9, 1.0, Vector3(0, 0, 0), stone_dark)
	var middle := Vector3(0, 0, -length - SHAFT_DEPTH * 0.5)
	box(Vector3(SHAFT_WIDTH + 1, 50, SHAFT_DEPTH), middle + Vector3(0, -DROP - 26, 0), stone_dark)
	if spire:
		column(12.2, 0.0, 17.0, middle + Vector3(0, HEIGHT + 1.0, 0), slate, 4)
		column(6.0, 0.0, 6.0, Vector3(0, HEIGHT + 1.0, -length * 0.5), slate, 4)
	if turn_degrees == 180:
		for side: float in [-1.0, 1.0]:
			box(Vector3(1, 60, length), Vector3(side * 4.3, -31, -length * 0.5), stone)
	else:
		box(Vector3(WIDTH + 1.4, 50, length), Vector3(0, -26, -length * 0.5), stone_dark)
