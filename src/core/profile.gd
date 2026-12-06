class_name Profile
extends RefCounted
## What the player has achieved across all games: campaign missions won and
## achievements earned. Stored in user://profile.cfg, apart from the save slots.

static var PATH := "user://profile.cfg"

static var missions: Dictionary = {}      # mission id -> months it took (best)
static var achievements: Dictionary = {}  # achievement id -> unix time earned
## Unsaved wins and honours stay in memory so save_file() can retry the whole profile.
static var save_failed := false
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


static func _read_profile(path: String, complete: bool = false) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var cf := ConfigFile.new()
	if cf.load(path) != OK:
		return {}
	var has_m := cf.has_section_key("campaign", "missions")
	var has_a := cf.has_section_key("progress", "achievements")
	# Legacy profiles may predate honours. A new write must contain both sections.
	if not (has_m or has_a) or (complete and not (has_m and has_a)):
		return {}
	var m: Variant = cf.get_value("campaign", "missions", {})
	var a: Variant = cf.get_value("progress", "achievements", {})
	if not (m is Dictionary and a is Dictionary):
		return {}
	return {"missions": m, "achievements": a}


## An interrupted replacement can leave the old file under .previous. Prefer that
## committed copy. A complete .tmp alone can also recover a first-ever save.
static func _recover(path: String) -> void:
	if FileAccess.file_exists(path):
		return
	var backup := path + ".previous"
	if FileAccess.file_exists(backup):
		DirAccess.rename_absolute(backup, path)
	elif not _read_profile(path + ".tmp", true).is_empty():
		DirAccess.rename_absolute(path + ".tmp", path)


static func load_file() -> void:
	_loaded = true
	var path := ProjectSettings.globalize_path(PATH)
	_recover(path)
	var data := _read_profile(path)
	save_failed = data.is_empty() and (FileAccess.file_exists(path) or FileAccess.file_exists(path + ".previous"))
	if data.is_empty():
		data = _read_profile(path + ".previous")
	missions = data.get("missions", {})
	achievements = data.get("achievements", {})


static func save_file() -> bool:
	save_failed = not _commit(ProjectSettings.globalize_path(PATH))
	return not save_failed


static func _commit(path: String) -> bool:
	_recover(path)
	var tmp := path + ".tmp"
	var backup := path + ".previous"
	var replacing := FileAccess.file_exists(path)
	if not replacing and FileAccess.file_exists(backup):
		return false
	# Never overwrite an unreadable profile with an empty or partial session.
	if replacing and _read_profile(path).is_empty():
		return false
	if DirAccess.dir_exists_absolute(tmp) or DirAccess.dir_exists_absolute(backup):
		return false
	var cf := ConfigFile.new()
	cf.set_value("campaign", "missions", missions)
	cf.set_value("progress", "achievements", achievements)
	if cf.save(tmp) != OK:
		return false
	var verified := _read_profile(tmp, true)
	if verified.is_empty() or verified.missions != missions or verified.achievements != achievements:
		return false
	if replacing:
		if FileAccess.file_exists(backup) and DirAccess.remove_absolute(backup) != OK:
			return false
		if DirAccess.rename_absolute(path, backup) != OK:
			return false
	if DirAccess.rename_absolute(tmp, path) != OK:
		if replacing:
			_recover(path)
		return false
	if replacing:
		DirAccess.remove_absolute(backup)
	return true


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


static func record_win(mission_id: String, months: int) -> bool:
	_ensure()
	var best := int(missions.get(mission_id, 1 << 30))
	missions[mission_id] = mini(best, months)
	return save_file()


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
