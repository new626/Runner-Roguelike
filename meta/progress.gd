class_name Progress
## Meta-Fortschritt: Runensplitter, gekaufte Runen und Startwaffe. Bleibt nach dem Tod erhalten.

## Wirkung und Preis der Runen. `step` gilt je Stufe, `costs` hat einen Preis je Stufe.
const RUNES: Dictionary[StringName, Dictionary] = {
	&"life": {"name": "Rune des Lebens", "text": "+%d Leben", "step": 20, "costs": [5, 10, 20]},
	&"blade": {"name": "Rune der Klinge", "text": "+%d %% Schaden", "step": 15, "costs": [5, 10, 20]},
	&"harvest": {"name": "Rune der Ernte", "text": "Besiegte Gegner heilen %d Leben", "step": 4, "costs": [5, 10, 20]},
}

const DEFAULT_PATH := "user://progress.json"

## Tests setzen hier eine eigene Datei, damit sie keinen Spielstand anfassen.
static var path := DEFAULT_PATH
static var shards := 0
static var levels: Dictionary[StringName, int] = {}
static var weapon := 0


static func _static_init() -> void:
	load_file()


static func load_file() -> void:
	var saved: Variant = null
	if FileAccess.file_exists(path):
		saved = JSON.parse_string(FileAccess.get_file_as_string(path))
	apply(saved if saved is Dictionary else {})


static func save() -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if not file:
		push_warning("Fortschritt nicht gespeichert: %s" % error_string(FileAccess.get_open_error()))
		return
	file.store_string(JSON.stringify(to_data(), "\t"))


static func to_data() -> Dictionary:
	return {"shards": shards, "weapon": weapon, "runes": levels}


## Übernimmt einen gelesenen Spielstand. Fehlendes und Ungültiges wird 0.
static func apply(data: Dictionary) -> void:
	shards = _number(data.get("shards"))
	weapon = _number(data.get("weapon"))
	levels.clear()
	var runes: Variant = data.get("runes")
	for id in RUNES:
		var level := _number(runes.get(id)) if runes is Dictionary else 0
		levels[id] = mini(level, RUNES[id].costs.size())


## Zwei Geräte haben getrennt weitergespielt: Der höhere Wert zählt, damit nichts verloren geht.
static func merge(data: Dictionary) -> void:
	var here := {"shards": shards, "weapon": weapon, "levels": levels.duplicate()}
	apply(data)
	shards = maxi(shards, here.shards)
	weapon = here.weapon
	for id in RUNES:
		levels[id] = maxi(levels[id], here.levels[id])


static func add_shards(count: int) -> void:
	shards += count
	save()


static func choose_weapon(index: int) -> void:
	if index != weapon:
		weapon = index
		save()


## Summe der Wirkung aller gekauften Stufen.
static func bonus(id: StringName) -> int:
	return levels[id] * RUNES[id].step


## Preis der nächsten Stufe, -1 wenn alle gekauft sind.
static func cost(id: StringName) -> int:
	var costs: Array = RUNES[id].costs
	return costs[levels[id]] if levels[id] < costs.size() else -1


static func buy(id: StringName) -> bool:
	var price := cost(id)
	if price < 0 or shards < price:
		return false
	shards -= price
	levels[id] += 1
	save()
	return true


## JSON kennt nur Kommazahlen, und die Datei kann von Hand verändert sein.
static func _number(value: Variant) -> int:
	return maxi(int(value), 0) if value is float else 0
