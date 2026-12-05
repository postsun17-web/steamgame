extends SceneTree
## Headless test runner:  godot --headless --path . -s res://tests/run_tests.gd
## Exits with code 1 when any check fails.

var _fails := 0
var _checks := 0


func _init() -> void:
	var t0 := Time.get_ticks_msec()
	_test_new_game()
	_test_construction()
	_test_run_years()
	_test_save_roundtrip()
	_test_determinism()
	_test_map_kinds()
	_test_i18n()
	_test_tools()
	print("\n%d checks, %d failed, %.1fs" % [_checks, _fails, (Time.get_ticks_msec() - t0) / 1000.0])
	quit(1 if _fails > 0 else 0)


func check(cond: bool, what: String) -> void:
	_checks += 1
	if not cond:
		_fails += 1
		print("  FAIL: ", what)


func _new(sd: int = 4242, kind: String = "harbor") -> World:
	return Scenario.new_game({"seed": sd, "map_kind": kind, "size": 120, "city": "Test"})


func _count(w: World, def_id: String) -> int:
	var n := 0
	for b: Building in w.buildings.values():
		if b.def_id == def_id:
			n += 1
	return n


func _run(w: World, ticks: int) -> void:
	for i in ticks:
		w.step()


func _test_new_game() -> void:
	print("new game")
	var w := _new()
	check(w.w == 120 and w.h == 120, "map size")
	check(_count(w, "office") == 1, "one office (got %d)" % _count(w, "office"))
	check(_count(w, "house") == 5, "five houses (got %d)" % _count(w, "house"))
	check(_count(w, "market") == 1, "one market")
	check(_count(w, "well") == 1, "one well")
	check(_count(w, "dock") == 1, "one dock (got %d)" % _count(w, "dock"))
	check(_count(w, "paddy") + _count(w, "field") == 2, "two farms")
	check(w.pop == Balance.START_POP, "start population %d" % w.pop)
	check(w.money == Balance.START_MONEY, "start money")
	check(w.food_total() >= Balance.START_FOOD, "start food %d" % w.food_total())
	check(w.stock("wood") == Balance.START_WOOD, "start wood %d" % w.stock("wood"))
	check(w.entry.x >= 0, "has an entry point")
	for b: Building in w.buildings.values():
		if b.def.needs_road:
			check(b.has_road, "%s has road access" % b.def_id)
		if b.def.is_house():
			check(w.linked_to_entry(b.access), "house linked to entry")
			check(w.water_cov[b.y * w.w + b.x] > 0, "house has water")


func _test_construction() -> void:
	print("construction")
	var w := _new()
	var s := w.start
	var spot := Vector2i(-1, -1)
	for j in range(s.y - 9, s.y + 10):
		for i in range(s.x - 9, s.x + 10):
			if spot.x < 0 and w.is_free_land(i, j) and w.is_free_land(i + 1, j):
				spot = Vector2i(i, j)
	check(spot.x >= 0, "found free land")
	var money := w.money
	check(w.place_road(spot.x, spot.y), "road placed")
	check(w.money == money - Balance.ROAD_COST, "road cost charged")
	check(not w.place_road(spot.x, spot.y), "no double road")
	check(w.can_place(BuildingDB.get_def("house"), spot.x, spot.y) == "err.occupied", "cannot build on road")
	var hb := w.place("house", spot.x + 1, spot.y)
	check(hb != null and hb.has_road, "house beside road has access")
	check(w.undo(), "undo house")
	check(w.building_at(spot.x + 1, spot.y) == null, "house gone after undo")
	check(w.demolish(spot.x, spot.y) == "road", "demolish road")
	check(w.road_at(spot.x, spot.y) == 0, "road gone")
	check(w.can_place(BuildingDB.get_def("dock"), s.x, s.y) != "", "dock needs water")
	var office: Building = null
	for b: Building in w.buildings.values():
		if b.def_id == "office":
			office = b
	check(w.demolish(office.x, office.y) == "", "office cannot be demolished")


func _test_run_years() -> void:
	print("run 3 years")
	var w := _new()
	var notices := {}
	w.notice.connect(func(kind: String, key: String, _a: Array, _t: Vector2i) -> void:
		notices[key] = int(notices.get(key, 0)) + 1)
	var max_walkers := 0
	var t0 := Time.get_ticks_msec()
	for m in 36:
		_run(w, Balance.TICKS_PER_DAY * Balance.DAYS_PER_MONTH)
		max_walkers = maxi(max_walkers, w.walkers.size())
	var ms := Time.get_ticks_msec() - t0
	print("  3 years in %d ms (%.3f ms/tick), pop %d, money %d, food %d, sentiment %.0f, walkers max %d" % [
		ms, ms / float(36 * 300), w.pop, w.money, w.food_total(), w.sentiment, max_walkers])
	print("  notices: ", notices)
	var tiers := {}
	for b: Building in w.buildings.values():
		if b.def.is_house():
			tiers[b.tier] = int(tiers.get(b.tier, 0)) + 1
	print("  house tiers: ", tiers, "  employed %d / workforce %d / jobs %d" % [w.employed, w.workforce, w.jobs])
	check(w.year == 831 and w.month == 4, "date advanced to 831-04 (got %d-%d)" % [w.year, w.month])
	check(w.pop >= 20, "village survives (pop %d)" % w.pop)
	check(max_walkers > 0, "walkers appeared")
	check(w.history.size() == 36, "36 monthly snapshots")
	check(notices.has("notice.harvest"), "a harvest happened")
	check(w.food_total() > 0, "food remains")
	check(not is_nan(w.sentiment), "sentiment is a number")


func _test_save_roundtrip() -> void:
	print("save round trip")
	var w := _new()
	_run(w, 900)
	var bytes := var_to_bytes(w.to_dict())
	var w2 := World.from_dict(bytes_to_var(bytes) as Dictionary)
	check(w2.pop == w.pop and w2.money == w.money, "pop and money survive")
	check(w2.buildings.size() == w.buildings.size(), "buildings survive")
	check(w2.walkers.size() == w.walkers.size(), "walkers survive")
	check(w2.terrain == w.terrain and w2.road == w.road, "map survives")
	print("  save size: %d bytes raw, %d compressed" % [bytes.size(), bytes.compress(FileAccess.COMPRESSION_ZSTD).size()])
	# The loaded world must continue exactly like the original.
	_run(w, 1500)
	_run(w2, 1500)
	check(w2.pop == w.pop and w2.money == w.money and w2.walkers.size() == w.walkers.size(),
		"loaded game continues identically (pop %d/%d money %d/%d)" % [w.pop, w2.pop, w.money, w2.money])


func _test_determinism() -> void:
	print("determinism")
	var a := _new(777)
	var b := _new(777)
	_run(a, 3000)
	_run(b, 3000)
	check(a.pop == b.pop and a.money == b.money and a.walkers.size() == b.walkers.size(), "same seed, same result")


func _test_map_kinds() -> void:
	print("map kinds")
	for kind in MapGen.KINDS:
		for sd in [11, 2025, 90001]:
			var w := _new(sd, kind)
			var land := 0
			for t in w.terrain:
				if Terrain.is_land(t):
					land += 1
			var share := float(land) / (w.w * w.h)
			var ok := _count(w, "house") == 5 and _count(w, "office") == 1 and _count(w, "dock") == 1
			if not ok or share < 0.2 or share > 0.85:
				print("  %s seed %d: land %.0f%% houses %d office %d dock %d farms %d" % [
					kind, sd, share * 100.0, _count(w, "house"), _count(w, "office"), _count(w, "dock"),
					_count(w, "paddy") + _count(w, "field")])
			check(ok, "%s/%d has a full starting village" % [kind, sd])
			check(share > 0.2 and share < 0.85, "%s/%d land share %.2f" % [kind, sd, share])


# =======================================================================================
# Translations
# =======================================================================================

func _scan(dir_path: String, rx: RegEx, out: Dictionary) -> void:
	var d := DirAccess.open(dir_path)
	if d == null:
		return
	for sub in d.get_directories():
		_scan(dir_path.path_join(sub), rx, out)
	for f in d.get_files():
		if not f.ends_with(".gd"):
			continue
		var text := FileAccess.get_file_as_string(dir_path.path_join(f))
		for m in rx.search_all(text):
			out[m.get_string(1)] = dir_path.path_join(f)


## Every key the game can ask for must exist, and Korean and English must be complete.
func _test_i18n() -> void:
	print("translations")
	var lang: Node = (load("res://src/core/lang.gd") as GDScript).new()
	lang.call("_load_all")
	var used := {}
	var rx := RegEx.new()
	rx.compile("Lang\\.t\\(\"([A-Za-z0-9_.]+)\"")
	_scan("res://src", rx, used)
	# Keys that the simulation hands to the interface as plain strings.
	var rx2 := RegEx.new()
	rx2.compile("\"((?:err|notice|chron|act|gripe|mood|say|house|need)\\.[a-z0-9_.]+)\"")
	_scan("res://src", rx2, used)
	for id in BuildingDB.ids():
		var def := BuildingDB.get_def(id)
		used[def.name_key()] = "BuildingDB"
		used[def.desc_key()] = "BuildingDB"
		if def.place != "land":
			used["place." + def.place] = "BuildingDB"
	for g in Goods.ALL:
		used[Goods.name_key(g)] = "Goods"
	for r in Roles.IDS:
		used["role." + r] = "Roles"
	for t in HousingDB.TIERS:
		used[t["key"]] = "HousingDB"
		for need: String in t["needs"]:
			used["need." + need] = "HousingDB"
	for o in MenuData.OVERLAYS:
		used["overlay." + o] = "MapView"
	for c in MenuData.CATS:
		used["cat." + c] = "Hud"
	for k in MapGen.KINDS:
		used["map." + k] = "MapGen"
		used["map." + k + ".desc"] = "MapGen"
	for m in MenuData.MODES:
		used["mode." + m] = "modes"
		used["mode." + m + ".desc"] = "modes"
	for i in 12:
		used["date.m%d" % (i + 1)] = "dates"
	for i in 4:
		used["season.%d" % i] = "dates"
	for cat in ["tax", "wage", "upkeep", "build", "interest"]:
		used["fin.cat." + cat] = "finance"
	for bus in Settings.BUSES:
		used["set.vol." + bus] = "settings"
	var missing: Array[String] = []
	for k: String in used:
		if k.ends_with(".") or k.ends_with("_"):
			continue
		if not lang.call("has", k):
			missing.append("%s (%s)" % [k, used[k]])
	check(missing.is_empty(), "keys used by the game but missing from i18n: %s" % ", ".join(missing))
	for l in ["ko", "en"]:
		var gaps: Array = lang.call("missing", l)
		check(gaps.is_empty(), "%s lacks: %s" % [l, ", ".join(gaps)])
	check((lang.get("available") as Array).has("ko") and (lang.get("available") as Array).has("en"), "ko and en are offered")
	print("  %d keys in use, %d defined" % [used.size(), (lang.call("all_keys") as Array).size()])
	lang.free()


# =======================================================================================
# Build-tool geometry and save files
# =======================================================================================

func _test_tools() -> void:
	print("tools and save files")
	var p := Iso.l_path(Vector2i(2, 2), Vector2i(6, 4))
	check(p.size() == 7 and p[0] == Vector2i(2, 2) and p[p.size() - 1] == Vector2i(6, 4), "L path covers both legs once")
	check(Iso.rect_tiles(Vector2i(3, 5), Vector2i(1, 4)).size() == 6, "rectangle works in any drag direction")
	check(Iso.to_tile(Iso.centre(17, 9)) == Vector2i(17, 9), "tile <-> screen round trip")
	check(Iso.to_tile(Iso.top(4, 30) + Vector2(0, 1)) == Vector2i(4, 30), "tile top corner maps back")

	var old_dir := SaveStore.DIR
	SaveStore.DIR = "user://test_saves/"
	for e in SaveStore.list():
		SaveStore.delete(e["slot"])
	var w := _new(77)
	_run(w, 300)
	var slot := SaveStore.new_slot()
	check(SaveStore.save_world(slot, w, "Test save", Minimap.render(w)), "save file is written")
	var entries := SaveStore.list()
	check(entries.size() == 1 and entries[0]["name"] == "Test save" and int(entries[0]["pop"]) == w.pop, "save list shows the header")
	check(SaveStore.thumb_texture(entries[0]) != null, "save carries a thumbnail")
	var back := SaveStore.load_world(slot)
	check(back != null and back.tick == w.tick and back.money == w.money and back.buildings.size() == w.buildings.size(), "save file loads back")
	check(SaveStore.rename(slot, "Renamed") and SaveStore.list()[0]["name"] == "Renamed", "rename")
	var out := ProjectSettings.globalize_path("user://test_saves/export_copy.bin")
	check(SaveStore.export_to(slot, out), "export")
	var imported := SaveStore.import_from(out)
	check(imported != "" and SaveStore.load_world(imported) != null, "import of an exported save")
	# Garbage must be refused, not crash.
	var junk := FileAccess.open("user://test_saves/junk.naru", FileAccess.WRITE)
	junk.store_string("this is not a save file")
	junk.close()
	check(SaveStore.load_world("junk") == null, "a broken file is refused")
	check(SaveStore.import_from(ProjectSettings.globalize_path("user://test_saves/junk.naru")) == "", "a broken file is not imported")
	var autos := {}
	for i in 5:
		var a := SaveStore.next_autosave_slot()
		autos[a] = true
		SaveStore.save_world(a, w, "auto")
	check(autos.size() == SaveStore.AUTOSAVES, "autosaves rotate through %d slots" % SaveStore.AUTOSAVES)
	for e in SaveStore.list():
		SaveStore.delete(e["slot"])
	DirAccess.remove_absolute(out)
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_saves/junk.naru"))
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_saves"))
	SaveStore.DIR = old_dir
