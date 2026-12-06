class_name Settings
extends RefCounted
## Player preferences, stored in user://settings.cfg.

static var PATH := "user://settings.cfg"
const BUSES: Array[String] = ["Master", "Music", "SFX", "Ambience"]

static var lang: String = ""            # "" = follow the system language
static var ui_scale: float = 0.0        # 0 = automatic from the window height
static var fullscreen: bool = false
static var edge_scroll: bool = false
static var autosave_months: int = 3     # 0 = off
static var last_setting: String = "korea_silla"
static var volume: Dictionary = {"Master": 0.8, "Music": 0.6, "SFX": 0.8, "Ambience": 0.6}
static var muted: Dictionary = {"Master": false, "Music": false, "SFX": false, "Ambience": false}


static func load_file() -> void:
	var cf := ConfigFile.new()
	if cf.load(PATH) != OK:
		return
	lang = str(cf.get_value("game", "lang", lang))
	ui_scale = float(cf.get_value("video", "ui_scale", ui_scale))
	fullscreen = bool(cf.get_value("video", "fullscreen", fullscreen))
	edge_scroll = bool(cf.get_value("game", "edge_scroll", edge_scroll))
	autosave_months = clampi(int(cf.get_value("game", "autosave_months", autosave_months)), 0, 12)
	last_setting = str(cf.get_value("game", "last_setting", last_setting))
	for bus in BUSES:
		volume[bus] = clampf(float(cf.get_value("audio", bus, volume[bus])), 0.0, 1.0)
		muted[bus] = bool(cf.get_value("audio", bus + "_muted", muted[bus]))


static func save_file() -> void:
	var cf := ConfigFile.new()
	cf.set_value("game", "lang", lang)
	cf.set_value("game", "edge_scroll", edge_scroll)
	cf.set_value("game", "autosave_months", autosave_months)
	cf.set_value("game", "last_setting", last_setting)
	cf.set_value("video", "ui_scale", ui_scale)
	cf.set_value("video", "fullscreen", fullscreen)
	for bus in BUSES:
		cf.set_value("audio", bus, volume[bus])
		cf.set_value("audio", bus + "_muted", muted[bus])
	cf.save(PATH)


## UI scale actually used: the chosen one, or one derived from the window height.
static func effective_ui_scale(window_height: float) -> float:
	if ui_scale > 0.0:
		return ui_scale
	if window_height >= 1900.0:
		return 2.0
	if window_height >= 1300.0:
		return 1.5
	if window_height >= 1150.0:
		return 1.25
	return 1.0
