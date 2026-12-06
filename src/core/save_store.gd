class_name SaveStore
extends RefCounted
## Save files in user://saves/. One self-contained file per slot (header, thumbnail and
## world), so a save can be copied out and brought back in as a single file.

## Folder the saves live in (the autoplay harness points this elsewhere).
static var DIR := "user://saves/"
const EXT := ".naru"
const MAGIC := "NARU-SAVE"
const AUTOSAVES := 3


static func _path(slot: String) -> String:
	return DIR + slot + EXT


static func ensure_dir() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))


static func exists(slot: String) -> bool:
	_recover(slot)
	return FileAccess.file_exists(_path(slot))


static func new_slot() -> String:
	var base := "save_%d" % int(Time.get_unix_time_from_system())
	var slot := base
	var n := 1
	while exists(slot):
		n += 1
		slot = "%s_%d" % [base, n]
	return slot


## The autosave slot to overwrite next: an unused one, else the oldest.
static func next_autosave_slot() -> String:
	var oldest := ""
	var oldest_t := INF
	for i in AUTOSAVES:
		var slot := "auto_%d" % (i + 1)
		if not exists(slot):
			return slot
		var t := float(FileAccess.get_modified_time(_path(slot)))
		if t < oldest_t:
			oldest_t = t
			oldest = slot
	return oldest


static func save_world(slot: String, w: World, title: String, thumb: Image = null) -> bool:
	ensure_dir()
	var data := {
		"magic": MAGIC,
		"version": World.SAVE_VERSION,
		"meta": {
			"name": title, "city": w.city_name, "setting": w.setting_id, "mode": w.mode,
			"year": w.year, "month": w.month, "pop": w.pop, "money": w.money,
			"time": int(Time.get_unix_time_from_system()),
			"written_us": int(Time.get_unix_time_from_system() * 1000000.0),
		},
		"thumb": thumb.save_png_to_buffer() if thumb != null else PackedByteArray(),
		"world": w.to_dict(),
	}
	return _commit(slot,data)


static func _recover(slot: String) -> void:
	var dst := ProjectSettings.globalize_path(_path(slot))
	if not FileAccess.file_exists(dst) and FileAccess.file_exists(dst + ".previous"):
		DirAccess.rename_absolute(dst + ".previous", dst)


## Keep the previous save until the new compressed file can be read back.
static func _commit(slot: String, data: Dictionary) -> bool:
	_recover(slot)
	var tmp := _path(slot) + ".tmp"
	var f := FileAccess.open_compressed(tmp, FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
	if f == null:
		return false
	f.store_var(data, false)
	f.close()
	var abs_tmp := ProjectSettings.globalize_path(tmp)
	var abs_dst := ProjectSettings.globalize_path(_path(slot))
	if _read(tmp).is_empty():
		return false
	var backup := abs_dst + ".previous"
	var replacing := FileAccess.file_exists(abs_dst)
	if replacing:
		if FileAccess.file_exists(backup) and DirAccess.remove_absolute(backup) != OK:
			return false
		if DirAccess.rename_absolute(abs_dst,backup) != OK:
			return false
	if DirAccess.rename_absolute(abs_tmp, abs_dst) != OK:
		_recover(slot)
		return false
	if replacing:
		DirAccess.remove_absolute(backup)
	return true


## Reads and checks a save file. Returns {} when the file is not a usable save.
static func _read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var f := FileAccess.open_compressed(path, FileAccess.READ, FileAccess.COMPRESSION_ZSTD)
	if f == null:
		return {}
	var v: Variant = f.get_var(false)
	f.close()
	if not (v is Dictionary):
		return {}
	var d: Dictionary = v
	if d.get("magic", "") != MAGIC or not (d.get("world") is Dictionary) or not (d.get("meta") is Dictionary):
		return {}
	if int(d.get("version", 0)) > World.SAVE_VERSION:
		return {}
	var wd: Dictionary = d["world"]
	for key in ["w", "h", "terrain", "fert", "nat", "road", "buildings"]:
		if not wd.has(key):
			return {}
	var n := int(wd["w"]) * int(wd["h"])
	if n <= 0 or n > 512 * 512:
		return {}
	for key in ["terrain", "fert", "nat", "road"]:
		if not (wd[key] is PackedByteArray) or (wd[key] as PackedByteArray).size() != n:
			return {}
	return d


static func load_world(slot: String) -> World:
	_recover(slot)
	var d := _read(_path(slot))
	if d.is_empty():
		return null
	return World.from_dict(d["world"])


## Newest first. Each entry: slot, name, city, year, month, pop, money, time, auto.
static func list() -> Array[Dictionary]:
	ensure_dir()
	var out: Array[Dictionary] = []
	var dir := DirAccess.open(DIR)
	if dir == null:
		return out
	for file in dir.get_files():
		if file.ends_with(EXT + ".previous"):
			_recover(file.trim_suffix(EXT + ".previous"))
	for file in dir.get_files():
		if not file.ends_with(EXT):
			continue
		var slot := file.trim_suffix(EXT)
		var d := _read(DIR + file)
		if d.is_empty():
			continue
		var m: Dictionary = (d["meta"] as Dictionary).duplicate()
		m["slot"] = slot
		m["auto"] = slot.begins_with("auto_")
		m["thumb"] = d.get("thumb", PackedByteArray())
		out.append(m)
	# The victory and successor checkpoints can be made within the same second.
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a.get("written_us", int(a.get("time", 0)) * 1000000)) > int(b.get("written_us", int(b.get("time", 0)) * 1000000)))
	return out


static func thumb_texture(entry: Dictionary) -> Texture2D:
	var buf: Variant = entry.get("thumb")
	if not (buf is PackedByteArray) or (buf as PackedByteArray).is_empty():
		return null
	var img := Image.new()
	if img.load_png_from_buffer(buf) != OK:
		return null
	return ImageTexture.create_from_image(img)


static func delete(slot: String) -> void:
	if exists(slot):
		var dst := ProjectSettings.globalize_path(_path(slot))
		if FileAccess.file_exists(dst + ".previous"):
			DirAccess.remove_absolute(dst + ".previous")
		DirAccess.remove_absolute(dst)


static func rename(slot: String, title: String) -> bool:
	var d := _read(_path(slot))
	if d.is_empty():
		return false
	(d["meta"] as Dictionary)["name"] = title
	return _commit(slot,d)


## Copies a save to a file the player chose.
static func export_to(slot: String, abs_path: String) -> bool:
	if not exists(slot):
		return false
	return DirAccess.copy_absolute(ProjectSettings.globalize_path(_path(slot)), abs_path) == OK


## Brings an exported save back in. Returns the new slot id, "" when the file is not a save.
static func import_from(abs_path: String) -> String:
	if _read(abs_path).is_empty():
		return ""
	ensure_dir()
	var slot := new_slot()
	if DirAccess.copy_absolute(abs_path, ProjectSettings.globalize_path(_path(slot))) != OK:
		return ""
	return slot
