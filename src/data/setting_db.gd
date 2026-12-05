class_name SettingDB
extends RefCounted
## The twelve stages a city can be founded in: three nations across four eras.
## Everything that differs between them is listed here (or in the translation tables,
## under keys that end in "@<nation>" or "@<setting id>"), so a stage is data, not code.
##
## threats   who raids the city: "pirate" lands from the sea, "horse" and "rebel" come
##           by road from the map edge.
## firearms  powder weapons are known: gunners can be raised (not before the guns reached the land).
## home      the city's place on the world map (see PortDB).
## exports   goods the wider world pays well for here; `imports` are scarce at home.

const NATIONS: Array[String] = ["korea", "china", "japan"]
const ERAS := 4

const DATA: Array[Dictionary] = [
	{"id": "korea_silla", "nation": "korea", "era": 0, "year": 828, "map": "island", "style": "korea_silla",
		"threats": ["pirate"], "firearms": false, "home": "cheonghae",
		"exports": ["pottery", "cloth", "paper"], "imports": ["silk", "tea", "spice"]},
	{"id": "china_tang", "nation": "china", "era": 0, "year": 830, "map": "delta", "style": "china_tang",
		"threats": ["rebel", "pirate"], "firearms": false, "home": "yangzhou",
		"exports": ["silk", "tea", "pottery"], "imports": ["spice", "iron", "luxury"]},
	{"id": "japan_heian", "nation": "japan", "era": 0, "year": 838, "map": "harbor", "style": "japan_heian",
		"threats": ["pirate"], "firearms": false, "home": "hakata",
		"exports": ["wood", "iron", "paper"], "imports": ["silk", "tea", "pottery"]},

	{"id": "korea_goryeo", "nation": "korea", "era": 1, "year": 1123, "map": "delta", "style": "korea_goryeo",
		"threats": ["pirate", "horse"], "firearms": false, "home": "byeokran",
		"exports": ["pottery", "paper", "cloth"], "imports": ["silk", "tea", "spice"]},
	{"id": "china_song", "nation": "china", "era": 1, "year": 1087, "map": "harbor", "style": "china_song",
		"threats": ["pirate", "rebel"], "firearms": false, "home": "quanzhou",
		"exports": ["pottery", "silk", "tea"], "imports": ["spice", "luxury", "wood"]},
	{"id": "japan_kamakura", "nation": "japan", "era": 1, "year": 1195, "map": "harbor", "style": "japan_kamakura",
		"threats": ["pirate", "horse"], "firearms": false, "home": "hakata",
		"exports": ["wood", "iron", "luxury"], "imports": ["silk", "pottery", "tea"]},

	{"id": "korea_joseon1", "nation": "korea", "era": 2, "year": 1426, "map": "harbor", "style": "korea_joseon1",
		"threats": ["pirate"], "firearms": true, "home": "busan",
		"exports": ["cloth", "paper", "pottery"], "imports": ["spice", "iron", "luxury"]},
	{"id": "china_ming", "nation": "china", "era": 2, "year": 1523, "map": "delta", "style": "china_ming",
		"threats": ["pirate", "rebel"], "firearms": true, "home": "ningbo",
		"exports": ["silk", "pottery", "tea"], "imports": ["spice", "iron", "luxury"]},
	{"id": "japan_muromachi", "nation": "japan", "era": 2, "year": 1469, "map": "harbor", "style": "japan_muromachi",
		"threats": ["rebel", "pirate"], "firearms": false, "home": "sakai",
		"exports": ["iron", "luxury", "paper"], "imports": ["silk", "pottery", "spice"]},

	{"id": "korea_joseon2", "nation": "korea", "era": 3, "year": 1678, "map": "peninsula", "style": "korea_joseon2",
		"threats": ["pirate", "rebel"], "firearms": true, "home": "busan",
		"exports": ["cloth", "paper", "luxury"], "imports": ["silk", "spice", "iron"]},
	{"id": "china_qing", "nation": "china", "era": 3, "year": 1757, "map": "delta", "style": "china_qing",
		"threats": ["pirate", "rebel"], "firearms": true, "home": "guangzhou",
		"exports": ["tea", "silk", "pottery"], "imports": ["spice", "luxury", "iron"]},
	{"id": "japan_edo", "nation": "japan", "era": 3, "year": 1641, "map": "island", "style": "japan_edo",
		"threats": ["rebel", "pirate"], "firearms": true, "home": "nagasaki",
		"exports": ["iron", "pottery", "luxury"], "imports": ["silk", "spice", "tea"]},
]

const DEFAULT_ID := "korea_silla"

static var _by_id: Dictionary = {}


static func _load() -> void:
	if not _by_id.is_empty():
		return
	for d in DATA:
		_by_id[d["id"]] = d


static func has(id: String) -> bool:
	_load()
	return _by_id.has(id)


static func get_setting(id: String) -> Dictionary:
	_load()
	return _by_id.get(id, _by_id[DEFAULT_ID])


static func ids() -> Array[String]:
	var out: Array[String] = []
	for d in DATA:
		out.append(d["id"])
	return out


static func find(nation: String, era: int) -> Dictionary:
	for d in DATA:
		if d["nation"] == nation and int(d["era"]) == era:
			return d
	return get_setting(DEFAULT_ID)


static func nation_of(id: String) -> String:
	return get_setting(id)["nation"]


static func era_of(id: String) -> int:
	return int(get_setting(id)["era"])


static func style_of(id: String) -> String:
	return get_setting(id)["style"]


static func name_key(id: String) -> String:
	return "setting." + id


static func desc_key(id: String) -> String:
	return "setting." + id + ".desc"


static func city_key(id: String) -> String:
	return "city." + id
