class_name DachStueck
extends BurgParts
## Ein Streckenstück über den Dächern, läuft nach -Z und endet auf Höhe 0 bei -length.
## Jedes Stück steht für sich, damit die Zufallslevel es später einzeln ziehen können.

## Durchlass zum Rutschen. Die Figur ist dabei 0,9 m hoch.
const SLIDE_GAP := 1.1


## Länge der Strecke bis zum nächsten Stück.
func length() -> float:
	return 0.0


func exit_transform() -> Transform3D:
	return Transform3D(Basis.IDENTITY, Vector3(0, 0, -length()))


## Haus mit begehbarem First. Die Dachschrägen sind zu steil zum Stehen.
func roof(from: float, to: float, height := 0.0, x := 0.0, width := 5.0) -> void:
	var middle := (from + to) * 0.5
	var long := from - to
	path(from, to, height, x, width)
	var half := width * 0.5
	var gable := PackedVector2Array([Vector2(-half - 3.4, -6.6), Vector2(half + 3.4, -6.6), Vector2(half, -0.9), Vector2(-half, -0.9)])
	slab(gable, long - 0.8, Vector3(x, height, middle), slate)
	var points := PackedVector3Array()
	for p in gable:
		for z: float in [-0.5, 0.5]:
			points.append(Vector3(p.x, p.y, z * (long - 0.8)))
	var hull := ConvexPolygonShape3D.new()
	hull.points = points
	var shape := CollisionShape3D.new()
	shape.shape = hull
	var body := StaticBody3D.new()
	body.position = Vector3(x, height, middle)
	body.collision_mask = 0
	body.add_child(shape)
	add_child(body)
	box(Vector3(width + 5.6, 50, long - 1.6), Vector3(x, height - 31.6, middle), stone_dark)
	# Fenster im Giebel: das sieht man beim Anlaufen.
	window(Vector2(1.5, 3.0), Vector3(x, height - 5.6, from - 0.35), 0.0, Color(1.0, 0.55, 0.2), 1.2)
	for side: float in [-1.0, 1.0]:
		var z := middle + side * long * 0.22
		box(Vector3(1.1, 4.4, 1.1), Vector3(x + side * (half + 1.3), height - 1.0, z), stone_dark)
		box(Vector3(1.4, 0.3, 1.4), Vector3(x + side * (half + 1.3), height + 1.3, z), stone)


## Begehbarer Boden mit grünen Kanten an beiden Enden.
func path(from: float, to: float, height := 0.0, x := 0.0, width := 5.0, lit := true) -> void:
	var middle := (from + to) * 0.5
	box(Vector3(width, 1.0, from - to), Vector3(x, height - 0.5, middle), stone, true)
	box(Vector3(width + 0.5, 0.35, from - to + 0.2), Vector3(x, height - 0.75, middle), stone_dark)
	var half := width * 0.5 - 0.2
	rune_band(Vector3(x - half, height + 0.02, to + 0.25), Vector3(x + half, height + 0.02, to + 0.25), Vector3.BACK, 0.62)
	if lit:
		light(Vector3(x, height + 0.6, to), RUNE_GREEN, 0.9, 4.5)


## Hindernis über die ganze Breite: nur im Rutschen geht es darunter durch.
func low_beam(from: float, to: float, width: float, top: float, x := 0.0) -> void:
	var size := Vector3(width, top - SLIDE_GAP, from - to)
	box(size, Vector3(x, (top + SLIDE_GAP) * 0.5, (from + to) * 0.5), stone_dark, true)
	for k in roundi(width / 1.1):
		box(Vector3(0.45, 0.5, 0.25), Vector3(x - width * 0.5 + 0.55 + k * 1.1, SLIDE_GAP + 1.0, from + 0.1), stone)
	rune_band(Vector3(x - width * 0.5 + 0.2, SLIDE_GAP + 0.05, from + 0.04), Vector3(x + width * 0.5 - 0.2, SLIDE_GAP + 0.05, from + 0.04), Vector3.UP, 0.5)
	light(Vector3(x, 0.6, from + 0.4), RUNE_GREEN, 1.2, 4.0)


## Wand zum Wandlaufen. side: -1 links, 1 rechts. face ist der Abstand der Wandfläche von der Mitte.
func run_wall(from: float, to: float, side: float, face: float, bottom: float, top: float, thick := 5.0) -> void:
	var middle := (from + to) * 0.5
	var long := from - to
	var x := side * (face + thick * 0.5)
	box(Vector3(thick, top - bottom, long), Vector3(x, (top + bottom) * 0.5, middle), stone, true)
	# Heller als der übrige Stein, damit sich die Figur beim Wandlauf abhebt.
	box(Vector3(0.12, 6.2, long - 0.8), Vector3(side * face, 2.9, middle), stone_light)
	rune_band(Vector3(side * (face - 0.09), 0.15, from - 0.6), Vector3(side * (face - 0.09), 0.15, to + 0.6), Vector3.UP, 0.85)
	light(Vector3(side * (face - 0.8), 1.2, middle), RUNE_GREEN, 1.5, 9.0)
	box(Vector3(thick + 0.6, 0.5, long + 0.6), Vector3(x, top, middle), stone_dark)
	var gable := PackedVector2Array([Vector2(-thick * 0.5, 0), Vector2(thick * 0.5, 0), Vector2(0, thick * 1.1)])
	slab(gable, long, Vector3(x, top + 0.25, middle), slate)


func checkpoint(z: float, width: float) -> void:
	trigger(Checkpoint.new(), Vector3(width, 4, 2), Vector3(0, 0.05, z), 2.0)
