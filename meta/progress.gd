class_name Progress
## Meta-Fortschritt: Runensplitter, gekaufte Runen und Startwaffe. Bleibt nach dem Tod erhalten.

## Wirkung und Preis der Runen. `step` gilt je Stufe, `costs` hat einen Preis je Stufe.
const RUNES: Dictionary[StringName, Dictionary] = {
	&"life": {"name": "Rune des Lebens", "text": "+%d Leben", "step": 20, "costs": [5, 10, 20]},
	&"blade": {"name": "Rune der Klinge", "text": "+%d %% Schaden", "step": 15, "costs": [5, 10, 20]},
	&"harvest": {"name": "Rune der Ernte", "text": "Besiegte Gegner heilen %d Leben", "step": 4, "costs": [5, 10, 20]},
}

## Tests setzen hier eine eigene Datei, damit sie keinen Spielstand anfassen.
static var path := "user://progress.json"
static var shards := 0
static var levels: Dictionary[StringName, int] = {}
static var weapon := 0


static func _static_init() -> void:
	load_file()


static func load_file() -> void:
	shards = 0
	weapon = 0
	levels.clear()
	var saved: Variant = null
	if FileAccess.file_exists(path):
		saved = JSON.parse_string(FileAccess.get_file_as_string(path))
	var data: Dictionary = saved if saved is Dictionary else {}
	shards = _number(data.get("shards"))
	weapon = _number(data.get("weapon"))
	var runes: Variant = data.get("runes")
	for id in RUNES:
		var level := _number(runes.get(id)) if runes is Dictionary else 0
		levels[id] = mini(level, RUNES[id].costs.size())


static func save() -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if not file:
		push_warning("Fortschritt nicht gespeichert: %s" % error_string(FileAccess.get_open_error()))
		return
	file.store_string(JSON.stringify({"shards": shards, "weapon": weapon, "runes": levels}, "\t"))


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
