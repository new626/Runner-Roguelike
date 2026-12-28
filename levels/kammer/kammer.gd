extends BurgParts
## Startkammer im Turm: achteckiger Runenraum. Links die Runensteine, rechts die Waffen, vorn das Tor zur Burg.
## Cyan ist hier erlaubt, weil es Veyras eigene Magie ist.

const CYAN := Color(0.04, 0.62, 1.0)
const RADIUS := 10.0
const HEIGHT := 8.5
const VAULT := 5.0
const GATE := Vector2(3.8, 5.8)
const HALL := 7.0
## Striche der Zeichen auf den Runensteinen, Mitte bei (0, 0), etwa 1 m hoch.
const GLYPHS: Dictionary[StringName, Array] = {
	&"life": [[0, -0.5, 0, 0.5], [0, 0.05, -0.34, 0.42], [0, 0.05, 0.34, 0.42]],
	&"blade": [[0, -0.5, 0, 0.5], [0, 0.5, -0.28, 0.16], [0, 0.5, 0.28, 0.16]],
	&"harvest": [[-0.2, 0.5, 0.22, 0.12], [0.22, 0.12, -0.22, -0.12], [-0.22, -0.12, 0.2, -0.5]],
}
const TALES: Array[String] = [
	"Im Dorf erzählen sie von einer Frau,\ndie nachts durch den Turm geht.",
	"Veyra nennen sie sie.\nDie einen sagen, sie sei ein Geist.",
	"Die anderen sagen, sie sei nie gestorben.\nSie sei nur immer wieder aufgewacht.",
]

@onready var _player: Player = $"../Player"


func _ready() -> void:
	seed(7)
	column(12.0, 12.0, 0.6, Vector3(0, -0.6, 0), stone)
	blocker(Vector3(24, 1, 24), Vector3(0, -0.5, 0))
	rune_circle(Vector3(0, 0.03, 0), 4.0, CYAN)
	light(Vector3(0, 3.2, 3.0), CYAN.lerp(Color.WHITE, 0.4), 1.6, 8.0)
	for k in 8:
		var side := BurgParts.new()
		side.rotation.y = k * TAU / 8.0
		add_child(side)
		_shell(side)
		match k:
			0: _gate(side)
			1: _rune_stone(side, &"life")
			2: _rune_stone(side, &"blade")
			3: _rune_stone(side, &"harvest")
			4: _moon_window(side)
			5: _plain_wall(side)
			6: _weapon_rack(side)
			7: _tale_stone(side)
	randomize()


## Eckpfeiler, Rippe und Gewölbefeld. Jede Seite baut nach -Z, die Wand steht bei z = -RADIUS.
func _shell(side: BurgParts) -> void:
	var half := RADIUS * tan(PI / 8.0)
	side.column(0.75, 0.55, HEIGHT, Vector3(half, 0, -RADIUS), stone_dark)
	side.column(0.55, 0.9, 0.6, Vector3(half, HEIGHT - 0.5, -RADIUS), stone_dark)
	var foot := Vector3(half, HEIGHT, -RADIUS)
	var before := foot
	for i in range(1, 9):
		var a := i / 8.0 * PI * 0.5
		var next := Vector3(foot.x * cos(a), HEIGHT + VAULT * sin(a), foot.z * cos(a))
		var rib := side.box(Vector3(0.4, 0.45, before.distance_to(next) + 0.15), (before + next) * 0.5, stone_dark)
		rib.look_at_from_position(side.to_global((before + next) * 0.5), side.to_global(next), Vector3.RIGHT)
		before = next
	# Das Gewölbe ist eine Pyramide knapp über den Rippen.
	var slope := Vector2(RADIUS + 0.6, VAULT + 0.6)
	var field := side.slab(PackedVector2Array([Vector2(-half - 0.4, 0), Vector2(half + 0.4, 0), Vector2(0, slope.length())]),
			0.2, Vector3(0, HEIGHT, -RADIUS - 0.6), slate)
	field.rotation.x = slope.angle_to(Vector2.DOWN)


func _plain_wall(side: BurgParts) -> void:
	side.box(Vector3(9.0, HEIGHT + 0.6, 1.0), Vector3(0, HEIGHT * 0.5, -RADIUS - 0.5), stone, true)
	side.arch_frame(Vector2(4.6, 6.6), 0.35, 0.5, Vector3(0, 0, -RADIUS), stone_dark)
	side.banner(Vector3(0, 6.2, -RADIUS + 0.25), Vector2(1.7, 4.4), 0.0)
	side.torch(Vector3(-2.9, 3.0, -RADIUS + 0.45))
	side.torch(Vector3(2.9, 3.0, -RADIUS + 0.45), false)


func _gate(side: BurgParts) -> void:
	var z := -RADIUS
	side.arch_wall(Vector3(9.0, HEIGHT + 0.6, 1.0), GATE, Vector3(0, 0, z - 0.5), stone)
	side.arch_frame(GATE, 0.5, 1.4, Vector3(0, 0, z - 0.5), stone_dark)
	side.rune_band(Vector3(-2.6, 6.9, z + 0.03), Vector3(2.6, 6.9, z + 0.03), Vector3.UP, 0.8, CYAN)
	for x: float in [-1.0, 1.0]:
		side.torch(Vector3(x * 3.1, 3.0, z + 0.45))
		side.blocker(Vector3(2.6, HEIGHT, 1.0), Vector3(x * (GATE.x * 0.5 + 1.3), HEIGHT * 0.5, z - 0.5))
		side.box(Vector3(1.0, 6.4, HALL), Vector3(x * (GATE.x * 0.5 + 0.5), 3.2, z - 0.5 - HALL * 0.5), stone, true)
	side.box(Vector3(GATE.x + 2.0, 0.6, HALL), Vector3(0, 6.1, z - 0.5 - HALL * 0.5), stone_dark)
	side.box(Vector3(GATE.x + 2.0, 1.0, HALL + 4.0), Vector3(0, -0.52, z - 2.5 - HALL * 0.5), stone, true)
	side.arch_frame(GATE, 0.5, 0.8, Vector3(0, 0, z - 0.5 - HALL), stone_dark)
	side.blocker(Vector3(GATE.x + 2.0, 6.0, 0.5), Vector3(0, 3.0, z - HALL - 3.5))
	# Grün heißt auch hier: Da geht es weiter.
	side.rune_band(Vector3(-1.8, 0.02, z - 0.2), Vector3(1.8, 0.02, z - 0.2), Vector3.FORWARD, 0.6)
	side.light(Vector3(0, 1.0, z - 1.0), RUNE_GREEN, 1.0, 4.5)
	# Die Burg als Schattenriss vor dem Nachthimmel.
	for t: Array in [[-9, -60, 3.0, 12, 12], [8, -72, 4.0, 15, 14], [-1.5, -120, 5.0, 14, 18], [16, -58, 2.8, 10, 10]]:
		side.tower(Vector3(t[0], -20, t[1]), t[2], 20 + t[3], t[4])


func _moon_window(side: BurgParts) -> void:
	var z := -RADIUS - 0.5
	var opening := Vector2(3.4, 5.6)
	side.box(Vector3(9.0, 2.0, 1.0), Vector3(0, 1.0, z), stone)
	side.arch_wall(Vector3(9.0, HEIGHT - 1.7, 1.0), opening, Vector3(0, 2.0, z), stone)
	side.arch_frame(opening, 0.35, 1.3, Vector3(0, 2.0, z), stone_dark)
	side.blocker(Vector3(9.0, HEIGHT, 1.0), Vector3(0, HEIGHT * 0.5, z))
	for x: float in [-0.6, 0.6]:
		side.box(Vector3(0.14, 5.2, 0.14), Vector3(x, 4.4, z), iron)
	for y: float in [3.4, 4.8]:
		side.box(Vector3(3.4, 0.12, 0.12), Vector3(0, y, z), iron)


func _rune_stone(side: BurgParts, id: StringName) -> void:
	_niche(side)
	var at := Vector3(0, 0, -RADIUS + 1.6)
	side.slab(arch(1.9, 3.1), 0.5, at, stone_dark)
	side.box(Vector3(2.4, 0.35, 1.1), at + Vector3(0, 0.17, 0), stone_dark)
	side.blocker(Vector3(2.4, 3.1, 1.1), at + Vector3(0, 1.55, 0))
	var front := at + Vector3(0, 0, 0.27)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for s: Array in GLYPHS[id]:
		_stroke(tool, Vector3(s[0], s[1], 0), Vector3(s[2], s[3], 0), Vector3.BACK, 0.09)
	var glyph := side._add(tool.commit(), front + Vector3(0, 1.85, 0), null)
	var pips: Array[MeshInstance3D] = []
	for i in Progress.RUNES[id].costs.size():
		pips.append(side.box(Vector3(0.2, 0.2, 0.04), front + Vector3((i - 1) * 0.42, 0.85, 0), null))
		pips[i].rotation.z = PI * 0.25
	var lamp := side.light(front + Vector3(0, 1.6, 0.9), CYAN, 0.0, 5.0)
	var spot := Interactable.new(1.9, 3.3)
	spot.position = at + Vector3(0, 0, 1.0)
	side.add_child(spot)
	var refresh := func() -> void:
		var level := Progress.levels[id]
		glyph.material_override = glow(CYAN, 0.45 + level * 0.45)
		lamp.light_energy = 0.4 + level * 0.4
		for i in pips.size():
			pips[i].material_override = glow(CYAN, 1.7) if i < level else iron
		spot.set_text(_rune_text(id))
	refresh.call()
	spot.used.connect(func() -> void:
		if Progress.buy(id):
			_player.apply_progress()
			refresh.call()
		elif Progress.cost(id) > 0:
			spot.set_text("Dir fehlen %d Splitter.\nGegner in der Burg lassen welche zurück." % (Progress.cost(id) - Progress.shards)))
	spot.body_exited.connect(func(_body: Node3D) -> void: refresh.call())


func _rune_text(id: StringName) -> String:
	var rune := Progress.RUNES[id]
	var level := Progress.levels[id]
	var effect: String = rune.text % (rune.step * mini(level + 1, rune.costs.size()))
	var price := Progress.cost(id)
	var last := "Vollständig erweckt" if price < 0 else "E   Erwecken für %d Splitter" % price
	if price > 0:
		effect = "Nächste Stufe: " + effect
	return "%s   %d/%d\n%s\n%s" % [rune.name, level, rune.costs.size(), effect, last]


func _weapon_rack(side: BurgParts) -> void:
	_niche(side)
	side.box(Vector3(7.2, 2.7, 0.2), Vector3(0, 1.75, -RADIUS + 0.9), stone_dark)
	for y: float in [0.45, 3.1]:
		side.box(Vector3(7.5, 0.18, 0.34), Vector3(0, y, -RADIUS + 0.95), wood)
	side.blocker(Vector3(7.5, 3.0, 1.2), Vector3(0, 1.5, -RADIUS + 0.6))
	side.light(Vector3(0, 2.6, -RADIUS + 3.0), Color(1.0, 0.72, 0.42), 1.6, 5.0)
	_hang_weapons.call_deferred(side)


## Nimmt die Waffen aus der Hand der Figur als Vorlage, dann stimmen Material und Konturen.
## Läuft erst, wenn die Figur bereit ist.
func _hang_weapons(side: BurgParts) -> void:
	var hero: HeroModel = _player.get_node("Visual/Model/Hero")
	for i in _player.weapons.size():
		var weapon := _player.weapons[i]
		hero.show_weapon(weapon.model, weapon.pair)
		var x := (i - (_player.weapons.size() - 1) * 0.5) * 2.4
		var size := 2.6 if weapon.pair else 1.4
		_hang(side, hero.weapon, Vector3(size, size, size), Vector3(x, 1.2, -RADIUS + 1.15))
		if weapon.pair:
			_hang(side, hero.weapon, Vector3(-size, size, size), Vector3(x, 2.0, -RADIUS + 1.15))
		var spot := Interactable.new(1.15, 3.9)
		spot.position = Vector3(x, 0, -RADIUS + 2.2)
		spot.set_text("%s\nE   In die Hand nehmen" % weapon.display_name)
		spot.used.connect(_player.equip.bind(weapon))
		side.add_child(spot)
	hero.show_weapon(_player.weapon.model, _player.weapon.pair)


func _hang(side: BurgParts, weapon: Node3D, size: Vector3, at: Vector3) -> void:
	var copy: Node3D = weapon.duplicate()
	copy.transform = Transform3D(Basis(Vector3.RIGHT, PI * 0.5) * Basis.from_scale(size), at)
	side.add_child(copy)


func _tale_stone(side: BurgParts) -> void:
	_niche(side)
	var at := Vector3(0, 0, -RADIUS + 1.2)
	side.slab(arch(3.0, 4.2), 0.5, at, stone_dark)
	side.blocker(Vector3(3.0, 4.2, 0.6), at + Vector3(0, 2.1, 0))
	for i in 4:
		side.rune_band(at + Vector3(-1.1, 0.7 + i * 0.6, 0.27), at + Vector3(1.1, 0.7 + i * 0.6, 0.27), Vector3.UP, 0.42, CYAN * 0.55)
	var spot := Interactable.new(1.9, 3.4)
	spot.position = at + Vector3(0, 0, 1.1)
	spot.set_text("E   Inschrift lesen")
	side.add_child(spot)
	var next := [0]
	spot.used.connect(func() -> void:
		spot.set_text(TALES[next[0]] + "\nE   Weiterlesen")
		next[0] = (next[0] + 1) % TALES.size())


func _niche(side: BurgParts) -> void:
	side.box(Vector3(9.0, HEIGHT + 0.6, 1.0), Vector3(0, HEIGHT * 0.5, -RADIUS - 0.5), stone, true)
	side.arch_frame(Vector2(5.4, 6.8), 0.4, 0.6, Vector3(0, 0, -RADIUS), stone_dark)
