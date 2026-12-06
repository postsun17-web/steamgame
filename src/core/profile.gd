class_name Profile
extends RefCounted
## What the player has achieved across all games: campaign missions won and
## achievements earned. Stored in user://profile.cfg, apart from the save slots.

static var PATH := "user://profile.cfg"

static var missions: Dictionary = {}      # mission id -> months it took (best)
static var achievements: Dictionary = {}  # achievement id -> unix time earned
static var _loaded: bool = false
const HONOURS := ["town", "festival", "merchant", "estate", "court", "challenge", "silla",
	"korea_silla","korea_goryeo","korea_joseon1","korea_joseon2",
	"china_tang","china_song","china_ming","china_qing",
	"japan_heian","japan_kamakura","japan_muromachi","japan_edo"]


static func qualifies(w: World, id: String) -> bool:
	if w.sandbox:
		return false
	if id == w.setting_id:
		var supply := int(w.civic.get("a0",0))
		var work := int(w.civic.get("a1",0))
		var special := int(w.civic.get("a2",0))
		match id:
			"korea_silla": return supply >= 3 and work >= 1 and special >= 1
			"korea_goryeo": return work >= 4 and TradeSys.afloat(w,"merchant") >= 2
			"korea_joseon1": return work >= 3 and w.requests_met >= 1
			"korea_joseon2": return work >= 5 and w.known_ports.size() >= 5
			"china_tang": return work >= 3 and w.stock("rice") >= 400
			"china_song": return special >= 3 and TradeSys.docks(w) >= 2
			"china_ming": return work >= 5 and MissionSys.value(w,["build","canal",1]) >= 4
			"china_qing": return special >= 5 and w.favor >= 70
			"japan_heian": return supply >= 1 and work >= 2
			"japan_kamakura": return int(w.civic.get("trust0",50)) >= 70 and int(w.civic.get("trust1",50)) >= 70
			"japan_muromachi": return special >= 3 and MissionSys.value(w,["build","shop",1]) >= 3
			"japan_edo": return special >= 4 and int(w.civic.get("trust2",50)) >= 75
	match id:
		"town": return w.pop >= 100
		"festival": return w.festivals >= 1
		"merchant": return w.trade_total >= 1000
		"estate": return MissionSys.value(w, ["tier", 6, 1]) > 0
		"court": return w.requests_met >= 3
		"challenge": return w.mode == "challenge" and w.mission_state == "won"
		"silla": return is_won("korea_silla_5")
	return false


static func load_file() -> void:
	_loaded = true
	missions = {}
	achievements = {}
	var cf := ConfigFile.new()
	if cf.load(PATH) != OK:
		return
	var m: Variant = cf.get_value("campaign", "missions", {})
	if m is Dictionary:
		missions = m
	var a: Variant = cf.get_value("progress", "achievements", {})
	if a is Dictionary:
		achievements = a


static func save_file() -> void:
	var cf := ConfigFile.new()
	cf.set_value("campaign", "missions", missions)
	cf.set_value("progress", "achievements", achievements)
	cf.save(PATH)


static func _ensure() -> void:
	if not _loaded:
		load_file()


static func is_won(mission_id: String) -> bool:
	_ensure()
	return missions.has(mission_id)


## A mission can be played when it is the first of its stage or the one before is won.
static func is_open(mission_id: String) -> bool:
	var prev := CampaignDB.previous(mission_id)
	return prev == "" or is_won(prev)


static func record_win(mission_id: String, months: int) -> void:
	_ensure()
	var best := int(missions.get(mission_id, 1 << 30))
	missions[mission_id] = mini(best, months)
	save_file()


static func won_count() -> int:
	_ensure()
	return missions.size()


static func has_achievement(id: String) -> bool:
	_ensure()
	return achievements.has(id)


## Returns true when the achievement is newly earned.
static func earn(id: String) -> bool:
	_ensure()
	if achievements.has(id):
		return false
	achievements[id] = int(Time.get_unix_time_from_system())
	save_file()
	return true
