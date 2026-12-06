extends Node
## Autoload "Lang": translations. Every string shown to the player goes through t().
## Tables are tab-separated files in res://i18n/ (first row: key, then one column per
## language), read at start-up so translators only ever edit text files.

signal changed

const DIR := "res://i18n/"
const ORDER: Array[String] = ["ko", "en", "ja", "zh_CN", "zh_TW"]
const NATIVE := {"ko": "한국어", "en": "English", "ja": "日本語", "zh_CN": "简体中文", "zh_TW": "繁體中文"}
## A language is offered once this share of all keys is translated.
const READY_SHARE := 0.98

var locale: String = "en"
var available: Array[String] = []
var _tables: Dictionary = {}     # locale -> {key: text}
var _keys: Dictionary = {}       # every key seen
var scope_setting: String = ""
var scope_nation: String = ""


func _ready() -> void:
	Settings.load_file()
	_load_all()
	var want := Settings.lang
	if want == "" or not available.has(want):
		want = _system_locale()
	if not available.has(want):
		want = "en" if available.has("en") else (available[0] if not available.is_empty() else "en")
	locale = want


func _system_locale() -> String:
	var sys := OS.get_locale()
	if sys.begins_with("ko"):
		return "ko"
	if sys.begins_with("ja"):
		return "ja"
	if sys.begins_with("zh"):
		return "zh_TW" if (sys.contains("TW") or sys.contains("HK") or sys.contains("Hant")) else "zh_CN"
	return "en"


func _load_all() -> void:
	_tables.clear()
	_keys.clear()
	var dir := DirAccess.open(DIR)
	if dir == null:
		return
	var files: Array[String] = []
	for f in dir.get_files():
		if f.ends_with(".tsv"):
			files.append(f)
	files.sort()
	for f in files:
		_load_file(DIR + f)
	available.clear()
	for l in ORDER:
		if _tables.has(l) and (_tables[l] as Dictionary).size() >= _keys.size() * READY_SHARE:
			available.append(l)


func _load_file(path: String) -> void:
	var text := FileAccess.get_file_as_string(path)
	var cols: PackedStringArray = []
	for raw in text.split("\n"):
		var line := raw.trim_suffix("\r")
		if line == "" or line.begins_with("#"):
			continue
		var cells := line.split("\t")
		if cols.is_empty():
			cols = cells
			continue
		var key := cells[0].strip_edges()
		if key == "":
			continue
		_keys[key] = true
		for i in range(1, mini(cells.size(), cols.size())):
			var v := cells[i]
			if v == "":
				continue
			var l := cols[i].strip_edges()
			if not _tables.has(l):
				_tables[l] = {}
			_tables[l][key] = v.replace("\\n", "\n")


func set_locale(l: String) -> void:
	if not available.has(l) or l == locale:
		return
	locale = l
	Settings.lang = l
	Settings.save_file()
	changed.emit()


func has(key: String) -> bool:
	return _keys.has(key)


## Names that differ by stage: a row keyed "b.office@china" or "b.office@japan_edo"
## replaces "b.office" while a city of that nation / setting is on screen.
func set_scope(setting_id: String, nation: String) -> void:
	scope_setting = setting_id
	scope_nation = nation


func _find(tb: Dictionary, key: String) -> String:
	if scope_setting != "":
		var s: String = tb.get(key + "@" + scope_setting, "")
		if s != "":
			return s
		s = tb.get(key + "@" + scope_nation, "")
		if s != "":
			return s
	return tb.get(key, "")


## Translated text for `key`. {0}, {1}... are replaced by `args`; an argument that is
## itself a translation key is translated first.
func t(key: String, args: Array = []) -> String:
	var s := _find(_tables.get(locale, {}), key)
	if s == "":
		s = _find(_tables.get("en", {}), key)
	if s == "":
		return key
	# Change only amount suffixes in the template, never words or player text.
	if scope_nation in ["china", "japan"] and key != "save.line":
		var unit := "몬" if scope_nation == "japan" else "문"
		s = s.replace("}냥", "}" + unit).replace("000냥", "000" + unit)
		for suffix in ["両", "两", "兩"]:
			s = s.replace("}" + suffix, "}文").replace("000" + suffix, "000文")
	for i in args.size():
		var a: Variant = args[i]
		var txt: String
		if a is String and (a as String).begins_with("@p:"):
			# A person: "@p:<seed>:<1 when a woman>", named in the language on screen.
			var parts := (a as String).split(":")
			var role := Roles.WOMAN if parts.size() > 2 and parts[2] == "1" else Roles.OFFICIAL
			txt = str(Names.person(int(parts[1]), role, locale, scope_nation if scope_nation != "" else "korea")["name"])
		elif a is String and a.begins_with("@street:") and a.count(":")==2:
			var district_id := int(a.get_slice(":",2))
			var setting: String = a.get_slice(":",1)
			txt = t("district.place.plain",[district_id]) if setting=="plain" else World.District.formal_name(setting,district_id)
		elif a is String and a.begins_with("@literal:"):
			txt = a.trim_prefix("@literal:")
		elif a is String and _keys.has(a):
			txt = t(a)
		elif a is int:
			txt = num(a)
		elif a is float:
			txt = "%.1f" % a
		else:
			txt = str(a)
		s = s.replace("{%d}" % i, txt)
	return s


## Integer with thousands separators.
static func num(n: int) -> String:
	var neg := n < 0
	var s := str(absi(n))
	var out := ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if neg else "") + s + out


func date(year: int, month: int) -> String:
	return t("date.ym", [str(year), str(month), t("date.m%d" % month)])


func season_name(season: int) -> String:
	return t("season.%d" % season)


## Keys that lack a translation in `l` (used by the tests).
func missing(l: String) -> Array[String]:
	var out: Array[String] = []
	var tb: Dictionary = _tables.get(l, {})
	for k in _keys:
		if not tb.has(k):
			out.append(k)
	return out


func all_keys() -> Array:
	return _keys.keys()
