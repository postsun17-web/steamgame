class_name Profile
extends RefCounted
## What the player has achieved across all games: campaign missions won and
## achievements earned. Stored in user://profile.cfg, apart from the save slots.

static var PATH := "user://profile.cfg"

static var missions: Dictionary = {}      # mission id -> months it took (best)
static var achievements: Dictionary = {}  # achievement id -> unix time earned
static var _loaded: bool = false
const HONOURS := ["town", "festival", "merchant", "estate", "court", "challenge", "silla"]


static func qualifies(w: World, id: String) -> bool:
	if w.sandbox:
		return false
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
