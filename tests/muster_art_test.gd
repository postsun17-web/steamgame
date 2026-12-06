extends SceneTree
## Compare the actual, unfiltered atlas pixels. Save one four-era proof per nation.

const FLAG := preload("res://src/view/company_flag.gd")
const ROOT := "res://assets/generated/"
const ROLES := [Roles.GUARD, Roles.SPEARMAN, Roles.ARCHER, Roles.GUNNER, Roles.RAIDER, Roles.REBEL, Roles.NOMAD]
const CELL := Vector2i(AtlasLayout.WALKER_W, AtlasLayout.WALKER_H)
const ROW := 84
const WIDTH := 560
const DIGITS := [
	"111101101101111", "010110010010111", "111001111100111", "111001111001111",
	"101101111001001", "111100111001111", "111100111101111", "111001010010010",
	"111101111101111", "111101111001111",
]

var seen := {}
var failed := 0
var frames := 0
var vessels := 0
var flags := 0


func _init() -> void:
	var output := ProjectSettings.globalize_path("res://.shots")
	_check(DirAccess.make_dir_recursive_absolute(output) == OK, "Cannot create .shots")
	for nation in SettingDB.NATIONS:
		var sheet := Image.create(WIDTH, ROW * SettingDB.ERAS, false, Image.FORMAT_RGBA8)
		sheet.fill(Color("233638"))
		for era in SettingDB.ERAS:
			var stage := SettingDB.find(nation, era)
			var id: String = stage.id
			var top := ROW * era
			_backdrop(sheet, top, int(stage.year), nation)
			_people(sheet, top, id)
			_fleet(sheet, top, id)
		sheet.resize(WIDTH * 3, sheet.get_height() * 3, Image.INTERPOLATE_NEAREST)
		_check(sheet.save_png(output.path_join("muster_" + nation + ".png")) == OK, "Cannot write " + nation)
	_check(frames == 12 * 7 * 16, "Missing walker frames")
	_check(vessels == 12 * 2, "Missing fleet headings")
	_check(flags == 12, "Missing flags")
	print("Muster: %d frames, %d fleet headings, %d flags, %d failures" % [frames, vessels, flags, failed])
	quit(1 if failed else 0)


func _people(sheet: Image, top: int, id: String) -> void:
	var atlas := _load_image("walkers_" + id)
	if atlas == null:
		return
	var size := Vector2i(CELL.x * 16, CELL.y * AtlasLayout.walker_rows())
	_check(atlas.get_size() == size, id + " incorrect walker sheet dimensions")
	if atlas.get_size() != size:
		return
	for role: int in ROLES:
		var key := Roles.id_of(role)
		var row := atlas.get_region(Rect2i(0, CELL.y * role, size.x, CELL.y))
		_unique(id, key, row)
		for dir in AtlasLayout.WALKER_DIRS:
			for frame in AtlasLayout.WALKER_FRAMES:
				var cell := AtlasLayout.walker_cell(role, dir, frame)
				var area := Rect2i(cell * CELL, CELL)
				var bounds := atlas.get_region(area).get_used_rect()
				_check(bounds.size.y >= 10 and bounds.size.x >= 3, "%s empty %s %d/%d" % [id, key, dir, frame])
				frames += 1
		var pose := AtlasLayout.walker_cell(role, 0, 1)
		var x := 44 + ROLES.find(role) * 26
		sheet.blend_rect(atlas, Rect2i(pose * CELL, CELL), Vector2i(x, top + 27))
	var flag: Image = FLAG.make(id, 0)
	_check(flag != null and flag.get_size() == Vector2i(16, 18) and flag.get_used_rect().has_area(), id + " bad flag")
	if flag != null and not flag.is_empty():
		sheet.blend_rect(flag, Rect2i(Vector2i.ZERO, flag.get_size()), Vector2i(235, top + 31))
		flags += 1


func _fleet(sheet: Image, top: int, id: String) -> void:
	var atlas := _load_image("objects_" + id)
	var path := ROOT + "objects_" + id + ".json"
	_check(FileAccess.file_exists(path), "Missing " + path)
	if atlas == null or not FileAccess.file_exists(path):
		return
	var meta: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not (meta is Dictionary) or not (meta.get("sprites") is Dictionary):
		_check(false, id + " invalid atlas metadata")
		return
	var sprites: Dictionary = meta.sprites
	var first: Image
	for heading in 2:
		var key := "warship_" + str(heading)
		var fleet := _sprite(atlas, sprites, id, key)
		var merchant := _sprite(atlas, sprites, id, "ship_" + str(heading))
		if fleet == null or merchant == null:
			continue
		_unique(id, key, fleet)
		_check(not _same(fleet, merchant), id + " reuses merchant pixels for " + key)
		if first != null:
			_check(not _same(first, fleet), id + " identical fleet headings")
		first = fleet
		_place_ship(sheet, fleet, 301 + 72 * heading, top, id)
		_place_ship(sheet, merchant, 447 + 72 * heading, top, id)
		vessels += 1


func _sprite(atlas: Image, sprites: Dictionary, id: String, key: String) -> Image:
	var entry: Dictionary = sprites.get(key, {})
	var area := Rect2i(int(entry.get("x", -1)), int(entry.get("y", -1)), int(entry.get("w", 0)), int(entry.get("h", 0)))
	if not area.has_area() or not Rect2i(Vector2i.ZERO, atlas.get_size()).encloses(area):
		_check(false, id + " invalid or missing " + key)
		return null
	var image := atlas.get_region(area)
	var used := image.get_used_rect()
	if not used.has_area():
		_check(false, id + " blank " + key)
		return null
	# Differences in transparent padding alone do not count as new artwork.
	return image.get_region(used)


func _place_ship(sheet: Image, art: Image, x: int, top: int, id: String) -> void:
	var size := art.get_size()
	_check(size.x <= 72 and size.y <= ROW - 4, id + " exceeds proof cell")
	var y := top + mini(66, (ROW + size.y) / 2 + 8)
	sheet.blend_rect(art, Rect2i(Vector2i.ZERO, size), Vector2i(x - size.x / 2, maxi(top + 2, y - size.y)))


func _backdrop(sheet: Image, top: int, year: int, nation: String) -> void:
	var accent: Color = {"korea": Color("337765"), "china": Color("974e39"), "japan": Color("485780")}[nation]
	sheet.fill_rect(Rect2i(1, top + 1, 36, ROW - 2), accent)
	sheet.fill_rect(Rect2i(37, top + 1, 225, ROW - 2), Color("909365"))
	sheet.fill_rect(Rect2i(37, top + 39, 225, 17), Color("aba072"))
	sheet.fill_rect(Rect2i(37, top + 56, 225, 1), Color("7d8156"))
	sheet.fill_rect(Rect2i(262, top + 1, 3, ROW - 2), Color("c0b282"))
	sheet.fill_rect(Rect2i(265, top + 1, 145, ROW - 2), Color("447d83"))
	sheet.fill_rect(Rect2i(411, top + 1, 148, ROW - 2), Color("538b8c"))
	for i in 34:
		var px := 268 + (i * 67 + year) % 279
		var py := top + 4 + (i * 17 + year) % 76
		if px < 401 or px > 413:
			sheet.fill_rect(Rect2i(px, py, 3 + i % 5, 1), Color("639797"))
	var date := str(year)
	var start := 19 - (date.length() * 8 - 2) / 2
	for n in date.length():
		var glyph: String = DIGITS[int(date[n])]
		for k in 15:
			if glyph[k] == "1":
				sheet.fill_rect(Rect2i(start + n * 8 + (k % 3) * 2, top + 37 + (k / 3) * 2, 2, 2), Color("f0dfad"))


func _load_image(key: String) -> Image:
	var path := ROOT + key + ".png"
	if not FileAccess.file_exists(path):
		_check(false, "Missing " + path)
		return null
	var image := Image.load_from_file(ProjectSettings.globalize_path(path))
	if image == null or image.is_empty():
		_check(false, "Unreadable " + path)
		return null
	return image


func _same(a: Image, b: Image) -> bool:
	return a.get_size() == b.get_size() and a.get_data() == b.get_data()


func _unique(id: String, key: String, image: Image) -> void:
	var tag := "%s/%s/%s" % [key, image.get_size(), hash(image.get_data())]
	_check(not seen.has(tag), "%s repeats %s from %s" % [id, key, seen.get(tag, "")])
	seen[tag] = id


func _check(ok: bool, label: String) -> void:
	if not ok:
		failed += 1
		if failed <= 20:
			printerr("MUSTER: ", label)
