class_name CampaignDB
extends RefCounted
## Campaign missions: five at Cheonghaejin and three elsewhere. The first mission of every
## stage is open from the start; each later one opens when the one before it is won.
##
## A mission is a new city with its own map, purse and time limit, and a list of goals.
## Goal forms (see MissionSys):
##   ["pop", n]               n residents
##   ["tier", t, n]           n homes at housing tier t or better (a manor counts as four)
##   ["build", id, n]         n buildings of that type standing
##   ["stock", good, n]       n units of the good in the storehouses
##   ["money", n]             n coins in the treasury
##   ["sentiment", n]         public mood of n or more
##   ["festival", n]          n festivals held
##   ["tools", n]             n farm tools in hand
##   ["repel", n]             n raids beaten off
##   ["troops", n]            n soldiers under arms
##   ["wall", n]              n sections of wall, gates and towers
##   ["trade", n]             n coins earned from overseas trade in all
##   ["ships", n]             n trade ships owned
##   ["ports", n]             n known ports abroad, including the first three
##   ["requests", n]          n court requests fulfilled
##   ["favor", n]             standing with the court of n or more
## `years` is the time allowed (0 = no limit); `threat` scales how hard raiders press
## (0 = the city is left in peace).

const DATA: Array[Dictionary] = [
	# ---- Unified Silla · Cheonghaejin ---------------------------------------------------
	{"id": "korea_silla_1", "setting": "korea_silla", "map": "island", "seed": 82801, "size": 112, "money": 6000, "years": 6, "threat": 0,
		"goals": [["pop", 120], ["tier", 2, 8], ["build", "guardpost", 1], ["civic", 1]]},
	{"id": "korea_silla_2", "setting": "korea_silla", "map": "harbor", "seed": 82802, "size": 128, "money": 5000, "years": 10, "threat": 1,
		"goals": [["pop", 300], ["tier", 3, 6], ["stock", "pottery", 40], ["repel", 1], ["civic", 2]]},
	{"id": "korea_silla_3", "setting": "korea_silla", "map": "peninsula", "seed": 82803, "size": 128, "money": 5000, "years": 15, "threat": 2,
		"goals": [["pop", 350], ["tier", 3, 12], ["build", "temple", 1], ["trade", 6000], ["civic", 3]]},
	{"id": "korea_silla_4", "setting": "korea_silla", "map": "harbor", "seed": 82804, "size": 128, "money": 5400, "years": 12, "threat": 1,
		"goals": [["ships", 2], ["ports", 5], ["trade", 9000], ["civic", 4]]},
	{"id": "korea_silla_5", "setting": "korea_silla", "map": "island", "seed": 82805, "size": 144, "money": 6000, "years": 18, "threat": 2,
		"goals": [["pop", 350], ["trade", 15000], ["requests", 1], ["festival", 2], ["repel", 2], ["civic", 5]]},

	# ---- Tang · Yangzhou ----------------------------------------------------------------
	{"id": "china_tang_1", "setting": "china_tang", "map": "delta", "seed": 83001, "size": 112, "money": 6000, "years": 6, "threat": 0,
		"goals": [["pop", 150], ["build", "granary", 2], ["stock", "rice", 400], ["civic", 1]]},
	{"id": "china_tang_2", "setting": "china_tang", "map": "delta", "seed": 83002, "size": 128, "money": 5000, "years": 10, "threat": 1,
		"goals": [["pop", 350], ["build", "tavern", 2], ["build", "theatre", 1], ["sentiment", 65], ["civic", 2]]},
	{"id": "china_tang_3", "setting": "china_tang", "map": "harbor", "seed": 83003, "size": 128, "money": 5000, "years": 15, "threat": 2,
		"goals": [["pop", 700], ["tier", 4, 8], ["stock", "rice", 1500], ["trade", 4000], ["civic", 3]]},

	# ---- Heian · Hakata -----------------------------------------------------------------
	{"id": "japan_heian_1", "setting": "japan_heian", "map": "harbor", "seed": 83801, "size": 112, "money": 6000, "years": 6, "threat": 0,
		"goals": [["pop", 120], ["tier", 2, 8], ["build", "temple", 1], ["civic", 1]]},
	{"id": "japan_heian_2", "setting": "japan_heian", "map": "peninsula", "seed": 83802, "size": 128, "money": 5000, "years": 10, "threat": 1,
		"goals": [["pop", 280], ["tier", 3, 6], ["stock", "wood", 200], ["stock", "iron", 60], ["civic", 2]]},
	{"id": "japan_heian_3", "setting": "japan_heian", "map": "harbor", "seed": 83803, "size": 128, "money": 5000, "years": 15, "threat": 1,
		"goals": [["pop", 550], ["build", "library", 1], ["stock", "paper", 80], ["ships", 2], ["favor", 60], ["civic", 3]]},

	# ---- Goryeo · Byeongnando -----------------------------------------------------------
	{"id": "korea_goryeo_1", "setting": "korea_goryeo", "map": "delta", "seed": 112301, "size": 112, "money": 6000, "years": 6, "threat": 0,
		"goals": [["pop", 150], ["tier", 2, 10], ["build", "market", 2], ["civic", 1]]},
	{"id": "korea_goryeo_2", "setting": "korea_goryeo", "map": "harbor", "seed": 112302, "size": 128, "money": 5000, "years": 10, "threat": 1,
		"goals": [["pop", 320], ["tier", 3, 6], ["stock", "pottery", 120], ["civic", 2]]},
	{"id": "korea_goryeo_3", "setting": "korea_goryeo", "map": "delta", "seed": 112303, "size": 128, "money": 5000, "years": 15, "threat": 2,
		"goals": [["pop", 700], ["tier", 4, 8], ["trade", 5000], ["wall", 30], ["repel", 2], ["civic", 3]]},

	# ---- Song · Quanzhou ----------------------------------------------------------------
	{"id": "china_song_1", "setting": "china_song", "map": "harbor", "seed": 108701, "size": 112, "money": 6000, "years": 6, "threat": 0,
		"goals": [["pop", 150], ["build", "taxoffice", 1], ["build", "warehouse", 2], ["civic", 1]]},
	{"id": "china_song_2", "setting": "china_song", "map": "peninsula", "seed": 108702, "size": 128, "money": 5000, "years": 10, "threat": 1,
		"goals": [["pop", 350], ["stock", "pottery", 100], ["stock", "cloth", 100], ["ships", 1], ["civic", 2]]},
	{"id": "china_song_3", "setting": "china_song", "map": "harbor", "seed": 108703, "size": 128, "money": 5000, "years": 15, "threat": 1,
		"goals": [["pop", 800], ["tier", 4, 12], ["build", "theatre", 2], ["trade", 8000], ["civic", 3]]},

	# ---- Kamakura · Hakata --------------------------------------------------------------
	{"id": "japan_kamakura_1", "setting": "japan_kamakura", "map": "harbor", "seed": 119501, "size": 112, "money": 6000, "years": 6, "threat": 0,
		"goals": [["pop", 130], ["tier", 2, 8], ["build", "shop", 2], ["civic", 1]]},
	{"id": "japan_kamakura_2", "setting": "japan_kamakura", "map": "harbor", "seed": 119502, "size": 128, "money": 5000, "years": 10, "threat": 1,
		"goals": [["pop", 300], ["build", "temple", 2], ["build", "school", 1], ["sentiment", 65], ["civic", 2]]},
	{"id": "japan_kamakura_3", "setting": "japan_kamakura", "map": "peninsula", "seed": 119503, "size": 128, "money": 5500, "years": 15, "threat": 3,
		"goals": [["pop", 500], ["wall", 40], ["troops", 40], ["repel", 3], ["civic", 3]]},

	# ---- Early Joseon · Busanpo ---------------------------------------------------------
	{"id": "korea_joseon1_1", "setting": "korea_joseon1", "map": "harbor", "seed": 142601, "size": 112, "money": 6000, "years": 6, "threat": 0,
		"goals": [["pop", 150], ["tier", 2, 10], ["build", "guardpost", 2], ["civic", 1]]},
	{"id": "korea_joseon1_2", "setting": "korea_joseon1", "map": "peninsula", "seed": 142602, "size": 128, "money": 5000, "years": 10, "threat": 1,
		"goals": [["pop", 350], ["tier", 3, 8], ["stock", "cloth", 150], ["civic", 2]]},
	{"id": "korea_joseon1_3", "setting": "korea_joseon1", "map": "harbor", "seed": 142603, "size": 128, "money": 5000, "years": 15, "threat": 2,
		"goals": [["pop", 650], ["build", "school", 2], ["sentiment", 70], ["troops", 30], ["repel", 2], ["civic", 3]]},

	# ---- Ming · Ningbo ------------------------------------------------------------------
	{"id": "china_ming_1", "setting": "china_ming", "map": "delta", "seed": 152301, "size": 112, "money": 6000, "years": 6, "threat": 0,
		"goals": [["pop", 160], ["build", "paddy", 4], ["stock", "rice", 500], ["civic", 1]]},
	{"id": "china_ming_2", "setting": "china_ming", "map": "harbor", "seed": 152302, "size": 128, "money": 5000, "years": 10, "threat": 1,
		"goals": [["pop", 380], ["stock", "pottery", 100], ["stock", "paper", 60], ["favor", 60], ["civic", 2]]},
	{"id": "china_ming_3", "setting": "china_ming", "map": "peninsula", "seed": 152303, "size": 128, "money": 5500, "years": 15, "threat": 3,
		"goals": [["pop", 700], ["tier", 4, 4], ["wall", 40], ["repel", 3], ["civic", 3]]},

	# ---- Muromachi · Sakai --------------------------------------------------------------
	{"id": "japan_muromachi_1", "setting": "japan_muromachi", "map": "harbor", "seed": 146901, "size": 112, "money": 6000, "years": 6, "threat": 0,
		"goals": [["pop", 140], ["tier", 2, 8], ["build", "canal", 12], ["civic", 1]]},
	{"id": "japan_muromachi_2", "setting": "japan_muromachi", "map": "delta", "seed": 146902, "size": 128, "money": 5000, "years": 10, "threat": 1,
		"goals": [["pop", 320], ["stock", "iron", 80], ["tools", 30], ["wall", 24], ["civic", 2]]},
	{"id": "japan_muromachi_3", "setting": "japan_muromachi", "map": "harbor", "seed": 146903, "size": 128, "money": 5000, "years": 15, "threat": 2,
		"goals": [["pop", 650], ["tier", 4, 12], ["money", 12000], ["festival", 3], ["ships", 3], ["civic", 3]]},

	# ---- Late Joseon · Dongnae ----------------------------------------------------------
	{"id": "korea_joseon2_1", "setting": "korea_joseon2", "map": "peninsula", "seed": 167801, "size": 112, "money": 6000, "years": 6, "threat": 0,
		"goals": [["pop", 160], ["build", "market", 2], ["build", "shop", 2], ["civic", 1]]},
	{"id": "korea_joseon2_2", "setting": "korea_joseon2", "map": "harbor", "seed": 167802, "size": 128, "money": 5000, "years": 10, "threat": 1,
		"goals": [["pop", 380], ["tier", 3, 10], ["trade", 3000], ["money", 8000], ["civic", 2]]},
	{"id": "korea_joseon2_3", "setting": "korea_joseon2", "map": "delta", "seed": 167803, "size": 128, "money": 5000, "years": 15, "threat": 1,
		"goals": [["pop", 750], ["tier", 4, 12], ["build", "library", 1], ["build", "theatre", 1], ["sentiment", 72], ["civic", 3]]},

	# ---- Qing · Guangzhou ---------------------------------------------------------------
	{"id": "china_qing_1", "setting": "china_qing", "map": "delta", "seed": 175701, "size": 112, "money": 6000, "years": 6, "threat": 0,
		"goals": [["pop", 170], ["build", "warehouse", 3], ["build", "fishery", 2], ["civic", 1]]},
	{"id": "china_qing_2", "setting": "china_qing", "map": "harbor", "seed": 175702, "size": 128, "money": 5000, "years": 10, "threat": 1,
		"goals": [["pop", 400], ["build", "depot", 1], ["stock", "pottery", 150], ["ships", 2], ["civic", 2]]},
	{"id": "china_qing_3", "setting": "china_qing", "map": "delta", "seed": 175703, "size": 144, "money": 5000, "years": 15, "threat": 2,
		"goals": [["pop", 900], ["tier", 4, 16], ["trade", 12000], ["money", 15000], ["civic", 3]]},

	# ---- Edo · Nagasaki -----------------------------------------------------------------
	{"id": "japan_edo_1", "setting": "japan_edo", "map": "island", "seed": 164101, "size": 112, "money": 6000, "years": 6, "threat": 0,
		"goals": [["pop", 140], ["tier", 2, 10], ["build", "firehouse", 2], ["civic", 1]]},
	{"id": "japan_edo_2", "setting": "japan_edo", "map": "harbor", "seed": 164102, "size": 128, "money": 5000, "years": 10, "threat": 0,
		"goals": [["pop", 340], ["build", "temple", 1], ["build", "tavern", 2], ["build", "shop", 3], ["civic", 2]]},
	{"id": "japan_edo_3", "setting": "japan_edo", "map": "peninsula", "seed": 164103, "size": 128, "money": 5000, "years": 15, "threat": 1,
		"goals": [["pop", 700], ["stock", "pottery", 150], ["trade", 8000], ["favor", 70], ["sentiment", 70], ["civic", 3]]},
]

const GOAL_KINDS: Array[String] = [
	"civic",
	"pop", "tier", "build", "stock", "money", "sentiment", "festival", "tools",
	"repel", "troops", "wall", "trade", "ships", "favor", "ports", "requests",
]

static var _by_id: Dictionary = {}


static func _load() -> void:
	if not _by_id.is_empty():
		return
	for d in DATA:
		_by_id[d["id"]] = d


static func has(id: String) -> bool:
	_load()
	return _by_id.has(id)


static func get_mission(id: String) -> Dictionary:
	_load()
	return _by_id.get(id, {})


static func of_setting(setting_id: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for d in DATA:
		if d["setting"] == setting_id:
			out.append(d)
	return out


## Number of the mission within its stage, starting at 1.
static func number(id: String) -> int:
	return int(id.get_slice("_", id.get_slice_count("_") - 1))


## The mission that must be won first ("" for the first of a stage).
static func previous(id: String) -> String:
	var n := number(id)
	if n <= 1:
		return ""
	return "%s_%d" % [get_mission(id).get("setting", ""), n - 1]


## The mission after this one in the same stage ("" after the last).
static func next_of(id: String) -> String:
	var nx := "%s_%d" % [get_mission(id).get("setting", ""), number(id) + 1]
	return nx if has(nx) else ""


## The victory screen can continue into the next era without locking free selection.
static func following(id: String) -> String:
	if not has(id):
		return ""
	var next := next_of(id)
	if not next.is_empty():
		return next
	var setting: String = get_mission(id)["setting"]
	var era := SettingDB.era_of(setting) + 1
	if era >= SettingDB.ERAS:
		return ""
	var stage := SettingDB.find(SettingDB.nation_of(setting), era)
	return str(stage["id"]) + "_1"


static func title_key(id: String) -> String:
	return "mission." + id


static func brief_key(id: String) -> String:
	return "mission." + id + ".brief"


## Options for Scenario.new_game().
static func start_opts(id: String, city: String) -> Dictionary:
	var m := get_mission(id)
	return {
		"setting": m["setting"], "mode": "campaign", "difficulty": 1, "mission": id,
		"map_kind": m["map"], "seed": m["seed"], "size": m["size"], "money": m["money"], "city": city,
		"threat": m.get("threat", 1),
	}
