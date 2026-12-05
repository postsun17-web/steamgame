class_name UnitDB
extends RefCounted
## Kinds of fighting men: the city's own companies and the raiders that come against it.
## hp / atk are per man; range is in tiles; speed in tiles per tick.

const DATA := {
	"spear": {"role": Roles.SPEARMAN, "hp": 10.0, "atk": 2.0, "range": 1.4, "speed": 0.085, "side": 0},
	"archer": {"role": Roles.ARCHER, "hp": 7.0, "atk": 1.3, "range": 4.5, "speed": 0.085, "side": 0, "shot": "arrow"},
	"gunner": {"role": Roles.GUNNER, "hp": 7.0, "atk": 2.6, "range": 4.0, "speed": 0.08, "side": 0, "shot": "gun", "firearms": true},
	"pirate": {"role": Roles.RAIDER, "hp": 9.0, "atk": 1.9, "range": 1.4, "speed": 0.09, "side": 1},
	"nomad": {"role": Roles.NOMAD, "hp": 8.0, "atk": 1.3, "range": 3.6, "speed": 0.11, "side": 1, "shot": "arrow"},
	"rebel": {"role": Roles.REBEL, "hp": 6.0, "atk": 1.3, "range": 1.4, "speed": 0.085, "side": 1},
}

## Companies the city can raise, in menu order.
const CITY: Array[String] = ["spear", "archer", "gunner"]

## Which raiders a setting's threat ("pirate" | "horse" | "rebel") sends.
const THREAT_UNIT := {"pirate": "pirate", "horse": "nomad", "rebel": "rebel"}


static func has(id: String) -> bool:
	return DATA.has(id)


static func unit(id: String) -> Dictionary:
	return DATA.get(id, DATA["spear"])


static func name_key(id: String) -> String:
	return "unit." + id


## Kinds a city of this setting may raise (firearms only where the age knows them).
static func available(setting_id: String) -> Array[String]:
	var out: Array[String] = []
	var guns: bool = SettingDB.get_setting(setting_id).get("firearms", false)
	for id in CITY:
		if DATA[id].get("firearms", false) and not guns:
			continue
		out.append(id)
	return out
