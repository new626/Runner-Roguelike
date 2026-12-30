extends BurgParts
## Burg: Wehrgang mit Lücke, Wandlauf am Turm, gebrochene Brücke, Tor und Hof als Arena.
## Start, Rücksetzpunkte, Gegnerplätze und Ziel liegen in burg_level.tscn.

const WIDTH := 6.0
## Durchlass unter dem Fallgitter. Die Figur ist im Rutschen 0,9 m hoch.
const SLIDE_GAP := 1.1


func _ready() -> void:
	seed(11)
	_rampart(34.0, 3.0)
	_rampart(-4.5, -34.0)
	_broken_edge(-4.5, 1.0)
	_tower_with_wall_run()
	_bridge(-55.0, -80.0)
	_broken_edge(-80.0, -1.0)
	_bridge(-88.0, -104.0)
	_gate(-104.0)
	_courtyard(-107.0, -136.0)
	_surroundings()
	_mist()
	randomize() # sonst wählt der Ritter in jedem Lauf dieselben Angriffe


func _rampart(from: float, to: float) -> void:
	var middle := (from + to) * 0.5
	box(Vector3(WIDTH, 1.0, from - to), Vector3(0, -0.5, middle), stone, true)
	box(Vector3(WIDTH + 0.9, 0.5, from - to + 0.3), Vector3(0, -1.2, middle), stone_dark)
	box(Vector3(WIDTH - 0.6, 40, from - to - 0.6), Vector3(0, -21.4, middle), stone)
	for side: float in [-1.0, 1.0]:
		var x := side * (WIDTH * 0.5 + 0.12)
		box(Vector3(0.55, 0.55, from - to), Vector3(x, 0.27, middle), stone_dark)
		blocker(Vector3(0.55, 0.9, from - to), Vector3(x, 0.45, middle))
		var z := from - 0.8
		while z > to + 1.0:
			if randf() < 0.86:
				var height := randf_range(0.9, 1.15) if randf() < 0.75 else randf_range(0.35, 0.6)
				box(Vector3(0.6, height, 1.25), Vector3(x, 0.55 + height * 0.5, z), stone)
				if height > 0.8:
					box(Vector3(0.78, 0.16, 1.42), Vector3(x, 0.55 + height, z), stone_dark)
			z -= 2.15
		z = from - 6.0
		while z > to:
			column(0.9, 0.55, 1.9, Vector3(side * (WIDTH * 0.5 + 0.2), -3.0, z), stone_dark, 4)
			z -= 5.4
	var pillar := from - 4.0
	while pillar > to + 3.0:
		for side: float in [-1.0, 1.0]:
			box(Vector3(0.75, 2.5, 0.75), Vector3(side * 3.15, 1.25, pillar), stone_dark)
			torch(Vector3(side * 3.15, 2.95, pillar))
		pillar -= 13.5
	_broken_edge(to, -1.0)


## Abgebrochene Kante: lose Steine und das grüne Runenband, das zum Sprung auffordert.
func _broken_edge(z: float, direction: float) -> void:
	for i in 11:
		var size := Vector3(randf_range(0.4, 0.95), randf_range(0.35, 0.8), randf_range(0.3, 1.0))
		var rubble := box(size, Vector3(-2.7 + i * 0.54, -0.22 - size.y * 0.5, z + direction * size.z * 0.35), stone)
		rubble.rotation = Vector3(randf_range(-0.1, 0.1), randf_range(-0.25, 0.25), randf_range(-0.12, 0.12))
	var edge := z - direction * 0.22
	rune_band(Vector3(-2.75, 0.02, edge), Vector3(2.75, 0.02, edge), Vector3(0, 0, -direction), 0.62)
	light(Vector3(0, 0.6, z), RUNE_GREEN, 0.9, 4.0)


func _tower_with_wall_run() -> void:
	var face := 3.1
	box(Vector3(9, 60, 21), Vector3(face + 4.5, -14, -48.5), stone, true)
	for z: float in [-38.6, -58.4]:
		box(Vector3(1.0, 60, 1.6), Vector3(face + 0.2, -14, z), stone_dark)
	box(Vector3(10.4, 0.9, 22.4), Vector3(face + 4.5, 15.6, -48.5), stone_dark)
	box(Vector3(10.0, 1.6, 22.0), Vector3(face + 4.5, 16.6, -48.5), stone)
	for corner: Vector2 in [Vector2(0.2, -38.5), Vector2(0.2, -58.5), Vector2(9, -38.5), Vector2(9, -58.5)]:
		column(1.1, 1.1, 4.0, Vector3(face + corner.x, 15.0, corner.y), stone)
		column(1.6, 0.0, 6.5, Vector3(face + corner.x, 19.0, corner.y), slate)
	column(7.4, 0.0, 17.0, Vector3(face + 4.8, 17.4, -48.5), slate, 4)
	# Heller als der übrige Stein, damit sich die Figur beim Wandlauf abhebt.
	box(Vector3(0.3, 5.2, 18.2), Vector3(face + 0.1, 1.9, -48.5), stone_light)
	rune_band(Vector3(face - 0.08, 0.15, -39.6), Vector3(face - 0.08, 0.15, -57.4), Vector3.UP, 0.85)
	for z: float in [-43.0, -48.5, -54.0]:
		window(Vector2(1.5, 4.4), Vector3(face, 5.0, z), -PI * 0.5, Color(1.0, 0.50, 0.18), 1.2)
	for z: float in [-45.75, -51.25]:
		banner(Vector3(face - 0.25, 10.8, z), Vector2(1.5, 5.6), -PI * 0.5)
	light(Vector3(face - 0.9, 1.0, -48.5), RUNE_GREEN, 1.6, 9.0)


func _bridge(from: float, to: float) -> void:
	var middle := (from + to) * 0.5
	box(Vector3(WIDTH, 1.0, from - to), Vector3(0, -0.5, middle), stone, true)
	_broken_edge(from, 1.0)
	var arches := roundi((from - to) / 9.0)
	var span := (from - to) / arches
	for k in arches:
		var z := from - span * (k + 0.5)
		arch_wall(Vector3(span, 13, WIDTH - 0.8), Vector2(span * 0.72, 11.5), Vector3(0, -14, z), stone_dark, PI * 0.5)
		box(Vector3(WIDTH, 40, span * 0.26), Vector3(0, -33, z - span * 0.5), stone_dark)
	for side: float in [-1.0, 1.0]:
		box(Vector3(0.45, 0.9, from - to), Vector3(side * 3.0, 0.45, middle), stone, true)
		box(Vector3(0.65, 0.16, from - to), Vector3(side * 3.0, 0.95, middle), stone_dark)
		for k in arches:
			var z := from - 4.0 - k * span
			box(Vector3(0.95, 2.1, 0.95), Vector3(side * 3.05, 1.05, z), stone_dark)
			torch(Vector3(side * 3.05, 2.5, z), k % 2 == 1)


func _gate(z: float) -> void:
	arch_wall(Vector3(17, 15, 3), Vector2(5.0, 8.6), Vector3(0, 0, z - 1.5), stone)
	arch_frame(Vector2(5.0, 8.6), 0.7, 3.5, Vector3(0, 0, z - 1.5), stone_dark)
	for side: float in [-1.0, 1.0]:
		blocker(Vector3(9.5, 15, 3), Vector3(side * 7.25, 7.5, z - 1.5))
	# Halb herabgelassenes Fallgitter: nur im Rutschen kommt man darunter durch.
	for k in 7:
		box(Vector3(0.13, 7.5, 0.13), Vector3(-2.25 + k * 0.75, SLIDE_GAP + 3.75, z - 1.6), iron)
	for k in 6:
		box(Vector3(5.0, 0.13, 0.13), Vector3(0, SLIDE_GAP + 0.5 + k * 1.2, z - 1.6), iron)
	box(Vector3(5.0, 0.3, 0.3), Vector3(0, SLIDE_GAP + 0.15, z - 1.6), iron)
	blocker(Vector3(5.0, 8.0, 0.3), Vector3(0, SLIDE_GAP + 4.0, z - 1.6))
	rune_band(Vector3(-2.4, SLIDE_GAP + 0.02, z - 1.43), Vector3(2.4, SLIDE_GAP + 0.02, z - 1.43), Vector3.UP, 0.4)
	light(Vector3(0, 0.6, z - 1.0), RUNE_GREEN, 1.2, 4.0)
	rune_band(Vector3(-6.0, 9.6, z + 0.03), Vector3(6.0, 9.6, z + 0.03), Vector3.UP, 1.1)
	for side: float in [-1.0, 1.0]:
		tower(Vector3(side * 9.5, -30, z - 1.5), 3.3, 52, 13)
		banner(Vector3(side * 4.9, 8.6, z + 0.15), Vector2(1.7, 5.4), 0.0)
	for k in 9:
		box(Vector3(1.1, 1.3, 1.2), Vector3(-6.4 + k * 1.6, 15.6, z - 0.4), stone)


## Hof hinter dem Tor: ebene Arena mit Arkaden, dahinter der Bergfried.
func _courtyard(from: float, to: float) -> void:
	var half := 12.0
	var middle := (from + to) * 0.5
	box(Vector3(half * 2.0 + 2.0, 1.0, from - to + 6.0), Vector3(0, -0.5, middle + 3.0), stone, true)
	box(Vector3(half * 2.0 + 2.0, 40, from - to), Vector3(0, -21, middle), stone_dark)
	for side: float in [-1.0, 1.0]:
		var x := side * (half + 0.5)
		var bay := (from - to) / 4.0
		blocker(Vector3(1.0, 9.0, from - to), Vector3(x, 4.5, middle))
		box(Vector3(0.6, 9.0, from - to), Vector3(x + side * 0.4, 4.5, middle), stone)
		for k in 4:
			var z := from - bay * (k + 0.5)
			arch_wall(Vector3(bay, 6.4, 0.7), Vector2(bay * 0.66, 5.2), Vector3(x - side * 0.2, 0, z), stone_light, PI * 0.5)
			box(Vector3(0.5, 7.0, 0.8), Vector3(x - side * 0.55, 3.5, z - bay * 0.5), stone_dark)
			if k < 3:
				torch(Vector3(x - side * 1.0, 3.2, z - bay * 0.5), k != 1)
			if k % 2:
				banner(Vector3(x - side * 0.62, 8.6, z), Vector2(1.6, 2.4), PI * 0.5)
		var top := from - 1.0
		while top > to:
			box(Vector3(1.1, 1.1, 1.2), Vector3(x, 9.5, top), stone)
			top -= 2.1
	rune_circle(Vector3(0, 0.02, middle), 5.0, Color(1.0, 0.08, 0.55))
	light(Vector3(0, 1.2, middle), Color(1.0, 0.15, 0.6), 0.9, 9.0)
	_keep(to)


func _keep(z: float) -> void:
	box(Vector3(26, 60, 16), Vector3(0, -4, z - 8.0), stone, true)
	column(18.5, 0.0, 26, Vector3(0, 26, z - 8.0), slate, 4)
	arch_frame(Vector2(3.4, 5.4), 0.6, 0.9, Vector3(0, 0, z), stone_dark)
	slab(arch(3.4, 5.4), 0.1, Vector3(0, 0, z + 0.08), glow(Color(0.02, 0.32, 0.10), 1.0))
	rune_band(Vector3(-2.6, 7.0, z + 0.05), Vector3(2.6, 7.0, z + 0.05), Vector3.UP, 0.8)
	window(Vector2(3.6, 9.0), Vector3(0, 13.5, z + 0.1), 0.0, Color(0.95, 0.30, 0.22), 1.1)
	for side: float in [-1.0, 1.0]:
		window(Vector2(1.8, 6.0), Vector3(side * 5.2, 14.0, z + 0.1), 0.0, Color(1.0, 0.55, 0.2), 1.1)
		torch(Vector3(side * 3.2, 3.2, z + 0.5))
		tower(Vector3(side * 13.5, -30, z - 2.0), 3.0, 68, 15)


func _surroundings() -> void:
	# x, z, Radius, Höhe über dem Nebel, Dachhöhe
	for t: Array in [[-13, -22, 2.8, 9, 10], [-19, -52, 4.2, 20, 15], [-30, -84, 5.0, 30, 19], [22, -20, 3.6, 13, 12],
			[30, -78, 5.2, 27, 18], [-46, -40, 5.5, 20, 18], [48, -112, 6.0, 40, 22], [-52, -128, 7.0, 50, 26],
			[16, 6, 3.0, 11, 11], [-17, 8, 3.4, 13, 12], [15, 32, 3.2, 14, 12], [-26, 36, 4.0, 20, 15]]:
		tower(Vector3(t[0], -40, t[1]), t[2], 40 + t[3], t[4])
	# Dächer der Unterstadt, die aus dem Nebel ragen
	for i in 84:
		var side := -1.0 if i % 2 else 1.0
		var at := Vector3(side * randf_range(12, 62), randf_range(-24, -15), randf_range(40, -130))
		var size := Vector3(randf_range(5, 9), 14, randf_range(6, 12))
		box(size, at - Vector3(0, 7, 0), stone_dark)
		var w := size.x * 0.62
		slab(PackedVector2Array([Vector2(-w, 0), Vector2(w, 0), Vector2(0, w * 1.5)]), size.z * 1.12, at, slate)
	# Der Runenturm in der Ferne
	var far := Vector3(86, -40, -215)
	column(19, 13, 150, far, stone_dark)
	column(13.5, 17.0, 7, far + Vector3(0, 146, 0), stone_dark)
	for k in 5:
		column(2.8, 0.0, 28, far + Vector3((k - 2) * 7.0, 152 + (2 - absi(k - 2)) * 6, 4), slate, 4)
	var out := Vector3(sin(-0.39), 0, cos(-0.39))
	rune_band(far + out * 17.6 + Vector3(0, 48, 0), far + out * 14.6 + Vector3(0, 138, 0), Vector3.UP.cross(out), 7.0)


## Nebel, der über den Wehrgang kriecht und an den Mauern hinabstürzt.
func _mist() -> void:
	for part: Array in [[34.0, 3.0], [-4.5, -34.0], [-55.0, -80.0], [-88.0, -104.0]]:
		var from: float = part[0]
		var to: float = part[1]
		BurgMist.ground(self, Vector2(WIDTH, from - to), Vector3(0, 0, (from + to) * 0.5))
		for side: float in [-1.0, 1.0]:
			BurgMist.fall_line(self, Vector3(side * 3.3, 0.6, from), Vector3(side * 3.3, 0.6, to), Vector3(side, 0, 0), 16.0)
		# Unter der Absprungkante, damit das grüne Band frei bleibt.
		BurgMist.fall_line(self, Vector3(-3, -0.9, from), Vector3(3, -0.9, from), Vector3.BACK, 14.0)
	BurgMist.ground(self, Vector2(25, 29), Vector3(0, 0, -121.5), 0.5)
	for side: float in [-1.0, 1.0]:
		BurgMist.fall_line(self, Vector3(side * 3.4, 15.2, -104.0), Vector3(side * 7.4, 15.2, -104.0), Vector3.BACK, 15.0, 0.6)
		BurgMist.fall_line(self, Vector3(side * 6.6, 25.6, -136.0), Vector3(side * 12.0, 25.6, -136.0), Vector3.BACK, 25.0)
	BurgMist.fall_line(self, Vector3(3.6, 16.0, -37.6), Vector3(11.8, 16.0, -37.6), Vector3.BACK, 28.0)
	# x, z, Radius, Höhe des Kranzes wie in _surroundings()
	for t: Array in [[-13, -22, 2.8, 9], [-19, -52, 4.2, 20], [-30, -84, 5.0, 30], [22, -20, 3.6, 13], [30, -78, 5.2, 27], [-17, 8, 3.4, 13], [16, 6, 3.0, 11]]:
		BurgMist.fall_ring(self, Vector3(t[0], t[3] + t[2] * 0.45, t[1]), t[2] * 1.24, t[3] + 14.0)
	BurgMist.sea(self, Vector2(220, 300), Vector3(0, -11, -60))
