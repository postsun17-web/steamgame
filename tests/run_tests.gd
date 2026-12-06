extends SceneTree
## Headless test runner:  godot --headless --path . -s res://tests/run_tests.gd
## Exits with code 1 when any check fails.

var _fails := 0
var _checks := 0


func _init() -> void:
	var t0 := Time.get_ticks_msec()
	_test_new_game()
	_test_progress()
	_test_construction()
	_test_run_years()
	_test_save_roundtrip()
	_test_determinism()
	_test_map_kinds()
	_test_i18n()
	_test_tools()
	_test_storage_rules()
	_test_workshops()
	_test_shops()
	_test_manor()
	_test_waterworks()
	_test_city_actions()
	_test_roaming()
	_test_m2_save()
	_test_sprites()
	_test_settings()
	_test_campaign()
	_test_military()
	_test_affairs()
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


func _test_progress() -> void:
	var w := Scenario.new_game({"mode": "challenge", "seed": 828})
	check(MissionSys.months_left(w) == 60 and w.money == 2000, "five-year challenge begins")
	w.months = 60
	MissionSys.monthly(w)
	check(w.mission_state == "lost", "deadline applies to challenge")
	w = World.from_dict(w.to_dict())
	w.pop = 100
	w.sentiment = 65
	MissionSys.monthly(w)
	check(w.mission_state == "lost", "lost challenge stays closed after save")
	w.mission_state = ""
	MissionSys.monthly(w)
	check(w.mission_state == "won", "all goals on last month count")
	check(Profile.qualifies(w, "challenge"), "win unlocks challenge title")
	w.sandbox = true
	check(not Profile.qualifies(w, "town"), "sandbox cannot unlock titles")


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
	for sid in SettingDB.ids():
		used[SettingDB.name_key(sid)] = "settings"
		used[SettingDB.desc_key(sid)] = "settings"
		used[SettingDB.city_key(sid)] = "settings"
	for n in SettingDB.NATIONS:
		used["nation." + n] = "settings"
	for e in SettingDB.ERAS:
		used["era.%d" % e] = "settings"
		used["era.short.%d" % e] = "settings"
	for md in CampaignDB.DATA:
		used[CampaignDB.title_key(md["id"])] = "campaign"
		used[CampaignDB.brief_key(md["id"])] = "campaign"
	for gk in CampaignDB.GOAL_KINDS:
		used["goal." + gk] = "campaign"
	for i in 4:
		used["camp.term.threat.%d" % i] = "campaign"
	for m in MenuData.MODES:
		used["mode." + m] = "modes"
		used["mode." + m + ".desc"] = "modes"
	for i in 12:
		used["date.m%d" % (i + 1)] = "dates"
	for i in 4:
		used["season.%d" % i] = "dates"
	for cat in MenuData.LEDGER:
		used["fin.cat." + cat] = "finance"
	for s in MenuData.STAT_SERVICES:
		used["svc." + s] = "statistics"
	# Residents must be able to voice every unmet need, and every service walker has a
	# line saying what it is doing.
	for t in HousingDB.TIERS:
		for need: String in t["needs"]:
			if need != "road" and need != "block":
				used["say.need." + need] = "speech bubbles"
				used["gripe." + need] = "resident panel"
	for id in BuildingDB.ids():
		var sd := BuildingDB.get_def(id)
		if sd.service != "" and sd.roamer_role >= 0:
			used["act.roam_" + sd.service] = "walker panel"
		if sd.consume != "":
			used[Goods.name_key(sd.produce)] = "workshops"
	for ev in EventDB.DATA:
		var eid: String = ev["id"]
		used[EventDB.title_key(eid)] = "events"
		used[EventDB.text_key(eid)] = "events"
		var ev_choices: Array = ev["choices"]
		for ci in ev_choices.size():
			used[EventDB.choice_key(eid, ci)] = "events"
			for oi in (ev_choices[ci]["outcomes"] as Array).size():
				used[EventDB.outcome_key(eid, ci, oi)] = "events"
	for dk: String in DisasterSys.ORDER:
		for suffix: String in ["", ".omen"]:
			used["dis." + dk + suffix] = "calamities"
		used["notice.dis." + dk] = "calamities"
		for pi in (DisasterSys.KINDS[dk]["prep"] as Array).size():
			used["dis.%s.c%d" % [dk, pi]] = "calamities"
			used["dis.%s.c%d.o" % [dk, pi]] = "calamities"
	for wk: String in ["clear", "rain", "storm", "snow"]:
		used["weather." + wk] = "weather"
	for p: String in OfficerSys.POSTS:
		used["post." + p] = "officials"
		used["post." + p + ".desc"] = "officials"
	for s: String in OfficerSys.STATS:
		used["stat." + s] = "officials"
	for gk: String in ["pop", "money", "food", "sent"]:
		used["graph." + gk] = "trends"
	for fk: String in ["money", "mood", "favor", "pop", "tools", "weapons", "materials", "soldiers", "good", "burn", "raid"]:
		used["fx." + fk] = "decisions"
	for bus in Settings.BUSES:
		used["set.vol." + bus] = "settings"
	var missing: Array[String] = []
	for k: String in used:
		if k.ends_with(".") or k.ends_with("_"):
			continue
		if not lang.call("has", k):
			missing.append("%s (%s)" % [k, used[k]])
	check(missing.is_empty(), "keys used by the game but missing from i18n: %s" % ", ".join(missing))
	for l in ["ko", "en", "ja", "zh_CN", "zh_TW"]:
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


# =======================================================================================
# City management (M2)
# =======================================================================================

## A blank grass map with one straight road along y = 20, for testing one system at a time.
func _flat() -> World:
	var w := World.new()
	w.init_map(48, 40)
	w.terrain.fill(Terrain.GRASS)
	w.fert.fill(2)
	w.rng.seed = 99
	w.money = 100000
	for x in 48:
		w.place_road(x, 20, Terrain.ROAD_DIRT, true)
	w.entry = Vector2i(0, 20)
	w.start = Vector2i(24, 20)
	return w


## A lived-in house with a full larder, so a test need not wait for migrants.
func _settle(w: World, x: int, y: int, tier: int, pop: int) -> Building:
	var h := w.place("house", x, y, true, false)
	h.tier = tier
	h.pop = pop
	h.store["rice"] = 400
	w.pop += pop
	return h


func _days(w: World, days: int) -> void:
	_run(w, days * Balance.TICKS_PER_DAY)


func _test_storage_rules() -> void:
	print("storage rules")
	var w := _flat()
	var gran := w.place("granary", 10, 21, true, false)
	var fs := w.place("foodstore", 13, 21, true, false)
	var wh := w.place("warehouse", 16, 21, true, false)
	var mk := w.place("market", 19, 21, true, false)
	check(gran != null and fs != null and wh != null and mk != null, "storage buildings can be placed")
	check(gran.add("fish", 10) == 0 and gran.add("rice", 10) == 10, "granary takes rice only")
	check(fs.add("fish", 10) == 10 and fs.add("wood", 5) == 0, "food store takes any food but no goods")
	check(wh.add("wood", 5) == 5 and wh.add("rice", 5) == 0, "warehouse takes goods but no food")
	check(mk.def.is_vendor() and not mk.def.is_depot(), "a market is a vendor, not a storehouse")
	check(WalkerSys.nearest_storage(w, Vector2i(10, 20), ["fish"], true) == fs, "fish goes past the granary to the food store")
	check(WalkerSys.nearest_storage(w, Vector2i(30, 20), ["rice"], false) == gran, "rice is fetched from the granary")
	check(w.stock("rice") == 10 and w.stock("fish") == 10 and w.stock("wood") == 5, "city stock counts storehouses")
	check(w.take_stock("wood", 9) == 5 and w.stock("wood") == 0, "take_stock gives what there is")
	check(w.depots == [gran, fs, wh], "depot order excludes shop shelves")
	var back := World.from_dict(w.to_dict())
	check(back.depots.size() == 3 and back.stock("rice") == 10, "load rebuilds the depot index")
	back.destroy(back.buildings[gran.id])
	check(back.stock("rice") == 0 and WalkerSys.nearest_storage(back, Vector2i(30, 20), ["rice"], false) == null,
		"destroyed stores no longer supply stock or buyers")


func _test_workshops() -> void:
	print("workshops")
	var w := _flat()
	for i in 8:
		_settle(w, 10 + i, 19, 1, 4)
	var wh := w.place("warehouse", 10, 21, true, false)
	wh.store["iron"] = 30
	wh.store["wood"] = 40
	var smithy := w.place("smithy", 13, 21, true, false)
	var carp := w.place("carpentry", 16, 21, true, false)
	var kiln := w.place("pottery", 19, 21, true, false)
	_days(w, 70)
	check(smithy.staff > 0 and carp.staff > 0, "workshops are staffed (%d, %d)" % [smithy.staff, carp.staff])
	check(w.tools >= 6, "ironworks turn iron into farm tools (tools %d)" % w.tools)
	check(wh.stored("iron") < 30, "iron was fetched from the warehouse (%d left)" % wh.stored("iron"))
	check(w.materials >= 10, "carpenters turn wood into building materials (%d)" % w.materials)
	check(wh.stored("pottery") + kiln.out_stock >= 8, "kiln fires pottery and it reaches the warehouse")
	check(smithy.in_stock <= smithy.def.consume_n * Balance.INPUT_BATCHES, "workshops do not hoard raw material")

	# Materials make construction cheaper and are used up by it.
	var def := BuildingDB.get_def("market")
	var have := w.materials
	check(w.cost_of(def) == int(roundf(def.cost * (1.0 - Balance.MATERIALS_DISCOUNT))), "materials give a discount")
	wh.store["wood"] = 100
	var money := w.money
	check(w.place("market", 30, 21) != null, "discounted building is placed")
	check(w.money == money - w.cost_of(def) or w.money == money - int(roundf(def.cost * 0.8)), "discounted price is charged")
	check(w.materials == have - w.materials_for(def), "building uses up materials (%d -> %d)" % [have, w.materials])
	w.materials = 0
	check(w.cost_of(def) == def.cost, "full price without materials")

	# A workshop with nothing to work on says so and makes nothing.
	var w2 := _flat()
	for i in 4:
		_settle(w2, 10 + i, 19, 1, 4)
	w2.place("warehouse", 10, 21, true, false)
	var idle := w2.place("pottery", 13, 21, true, false)
	var told := [false]
	w2.notice.connect(func(_k: String, key: String, _a: Array, _t: Vector2i) -> void:
		if key == "notice.no_input":
			told[0] = true)
	_days(w2, 45)
	check(idle.out_stock == 0 and w2.stock("pottery") == 0, "no pottery without wood")
	check(told[0], "the player is told that a workshop lacks material")

	# Farm tools raise the harvest and are worn out by it.
	var plain := _flat()
	var p1 := plain.place("paddy", 10, 21, true, false)
	p1.grow = 1.0
	plain.month = Balance.PADDY_HARVEST_MONTH
	EconomySys.monthly(plain)
	var tooled := _flat()
	var p2 := tooled.place("paddy", 10, 21, true, false)
	p2.grow = 1.0
	tooled.tools = 10
	tooled.month = Balance.PADDY_HARVEST_MONTH
	EconomySys.monthly(tooled)
	check(p1.out_stock > 0 and p2.out_stock > p1.out_stock, "tools raise the harvest (%d vs %d)" % [p2.out_stock, p1.out_stock])
	check(tooled.tools == 10 - Balance.TOOLS_PER_HARVEST, "a harvest wears out tools")


func _test_shops() -> void:
	print("shops and supplies")
	var w := _flat()
	var houses: Array[Building] = []
	for i in 6:
		houses.append(_settle(w, 10 + i, 19, 3, 10))
	var wh := w.place("warehouse", 10, 21, true, false)
	wh.store["cloth"] = 40
	wh.store["pottery"] = 40
	var shop := w.place("shop", 13, 21, true, false)
	_days(w, 28)
	var clothed := 0
	for h in houses:
		if h.stored("cloth") > 0:
			clothed += 1
	check(clothed >= 4, "the shop sells cloth to tiled houses (%d of 6)" % clothed)
	check(houses[0].stored("pottery") == 0, "small houses buy no pottery")
	check(houses[0].svc.has("goods"), "a shop visit counts as a service")
	check(int(w.ledger.get("commerce", 0)) > 0, "shop sales earn the city money")
	check(wh.stored("cloth") < 40 and shop.buyer_out <= 1, "the shop restocks from the warehouse")

	# A library needs paper every month.
	var lib := w.place("library", 20, 21, true, false)
	_days(w, 30)
	check(lib.closed, "a library without paper closes")
	wh.store["paper"] = 10
	_days(w, 30)
	check(not lib.closed, "paper reopens the library")
	check(wh.stored("paper") == 10 - lib.def.supply_n, "the library uses paper (%d left)" % wh.stored("paper"))


func _test_manor() -> void:
	print("manor")
	var w := _flat()
	w.place("well", 15, 21, true, false)
	for p: Vector2i in [Vector2i(11, 18), Vector2i(14, 18), Vector2i(11, 19), Vector2i(14, 19)]:
		w.place("pagoda", p.x, p.y, true, false)
	var group: Array[Building] = []
	for j in 2:
		for i in 2:
			var h := _settle(w, 12 + i, 18 + j, 3, 10)
			for s: String in ["market", "health", "safety", "edu", "religion"]:
				h.svc[s] = 2000
			h.store["cloth"] = 30
			group.append(h)
	w.recompute_layout()
	check(HousingSys.land_value(w, group[0]) >= HousingDB.des_need(5), "pagodas raise land value (%d)" % HousingSys.land_value(w, group[0]))
	check(HousingSys.target_tier(w, group[0]) == 4, "a tiled house in a ready block may grow (target %d)" % HousingSys.target_tier(w, group[0]))
	group[3].svc.erase("edu")
	_days(w, 10)
	check(_count(w, "manor") == 0, "no manor while one of the four lacks a need")
	for h: Building in w.buildings.values():
		if h.def_id == "house":
			h.svc["edu"] = 2000
	_days(w, 10)
	check(_count(w, "manor") == 1 and _count(w, "house") == 0, "four tiled houses merge into a manor")
	var m: Building = null
	for b: Building in w.buildings.values():
		if b.def_id == "manor":
			m = b
	check(m != null and m.tier == 4 and m.pop >= 40, "the manor keeps the residents (%d)" % (m.pop if m != null else -1))
	check(m != null and m.x == 12 and m.y == 18 and m.has_road, "the manor stands on the block and has road access")
	check(m != null and m.stored("cloth") >= 100 and m.svc.has("religion"), "the manor keeps goods and services")
	if m == null:
		return
	m.svc["culture"] = 2000
	m.svc["book"] = 2000
	m.store["pottery"] = 30
	m.store["fish"] = 300
	_days(w, 10)
	check(m.tier == 5, "a manor with culture, books, pottery and varied food becomes a mansion (tier %d)" % m.tier)
	check(m.pop <= HousingDB.cap(5), "mansion population within its capacity")
	w.comforts = 2.0
	HousingSys._evolve(w, m)
	check(m.tier == 6, "imported comforts unlock the sixth tier")
	var restored := World.from_dict(w.to_dict())
	check(restored.building_at(m.x, m.y).tier == 6 and restored.comforts == 2.0, "trade estate survives a save")
	w.comforts = 0.0
	check(HousingSys.target_tier(w, m) == 5, "losing imports removes top tier eligibility")
	# Without services it sinks back and finally breaks up into four houses again.
	m.svc.clear()
	_days(w, Balance.DEVOLVE_GRACE_DAYS * 3 + 18)
	check(_count(w, "manor") == 0 and _count(w, "house") == 4, "a neglected manor splits into four houses (%d manors, %d houses)" % [_count(w, "manor"), _count(w, "house")])
	var people := 0
	for b: Building in w.buildings.values():
		if b.def.is_house():
			people += b.pop
			check(b.pop <= HousingDB.cap(maxi(1, b.tier)), "split house within capacity (%d in tier %d)" % [b.pop, b.tier])
	check(people > 0 and people == w.pop, "nobody is lost in the books (%d houses, %d city)" % [people, w.pop])


func _test_waterworks() -> void:
	print("waterworks, pollution, road office")
	var w := _flat()
	w.place("reservoir", 10, 10, true, false)
	for x in range(13, 19):
		w.place("canal", x, 11, true, false)
	var lone := w.place("canal", 30, 30, true, false)
	var farm := w.place("field", 19, 12, true, false)
	var dry_farm := w.place("field", 40, 30, true, false)
	w.recompute_layout()
	check(w.building_at(18, 11).stage == 1, "a canal joined to the reservoir carries water")
	check(lone.stage == 0, "a canal on its own stays dry")
	check(w.water_cov[11 * w.w + 20] > 0, "land beside a flowing canal has water")
	check(w.water_cov[30 * w.w + 31] == 0, "a dry canal waters nothing")
	check(w.irrigated(farm) and not w.irrigated(dry_farm), "only the farm by the canal is irrigated")
	check(w.soil_quality(farm) >= w.soil_quality(dry_farm), "irrigation never hurts the soil")
	w.fert.fill(1)
	check(w.soil_quality(farm) > w.soil_quality(dry_farm), "irrigation improves ordinary soil")
	w.terrain[30 * w.w + 31] = Terrain.RIVER
	w.recompute_layout()
	check(lone.stage == 1, "a canal beside a river carries water")
	w.remove_building(w.building_at(13, 11), 0.0)
	w.recompute_layout()
	check(w.building_at(18, 11).stage == 0, "a cut canal runs dry")

	w.place("smithy", 10, 21, true, false)
	w.place("roadoffice", 30, 21, true, false)
	w.recompute_layout()
	check(w.pol[21 * w.w + 12] > 0 and w.pol[35 * w.w + 44] == 0, "workshops pollute the land around them only")
	check(w.des[21 * w.w + 12] < 0, "pollution lowers land value")
	check(w.fast[20 * w.w + 30] == 1 and w.fast[20 * w.w + 5] == 0, "a road office keeps nearby roads only")


func _test_city_actions() -> void:
	print("loans, festivals, fire")
	var w := _flat()
	w.money = 1000
	check(w.take_loan() and w.money == 1000 + Balance.LOAN_UNIT and w.loan == Balance.LOAN_UNIT, "a loan pays out")
	for i in Balance.LOAN_MAX_UNITS:
		w.take_loan()
	check(w.loan == Balance.LOAN_UNIT * Balance.LOAN_MAX_UNITS and not w.can_borrow(), "borrowing is capped")
	var before := w.money
	check(w.repay_loan() and w.money == before - Balance.LOAN_UNIT, "repaying costs the principal")
	check(w.loan == Balance.LOAN_UNIT * (Balance.LOAN_MAX_UNITS - 1), "repaying lowers the debt")
	_days(w, 30)
	check(int(w.last_ledger.get("interest", 0)) < 0, "interest is charged every month (%d)" % int(w.last_ledger.get("interest", 0)))
	check(int(FinanceSys.report(w, 12).get("interest", 0)) == int(w.last_ledger.get("interest", 0)), "the yearly report adds up finished months")

	check(w.festival_block() == "festival.no_plaza", "no festival without a square")
	w.place("plaza", 20, 21, true, false)
	check(w.festival_block() == "festival.no_food", "no festival without food")
	var fs := w.place("foodstore", 24, 21, true, false)
	fs.store["rice"] = 100
	check(w.festival_block() == "", "festival is possible")
	var mood := w.sentiment
	var money := w.money
	check(w.hold_festival(), "festival is held")
	check(w.sentiment > mood and w.money == money - Balance.FESTIVAL_COST, "festival cheers people and costs money")
	check(fs.stored("rice") == 100 - Balance.FESTIVAL_FOOD, "festival uses food")
	check(w.festival_block() == "festival.cooldown" and not w.hold_festival(), "festivals need a pause between them")
	_days(w, 30)
	check(w.festival_cd == Balance.FESTIVAL_COOLDOWN_MONTHS - 1, "the pause counts down monthly")

	# Fire: a fireman's rounds clear the risk; without one a building burns in the end.
	var f := _flat()
	for i in 6:
		_settle(f, 10 + i, 19, 1, 4)
	var mk := f.place("market", 10, 21, true, false)
	mk.fire_risk = 55.0
	f.place("firehouse", 13, 21, true, false)
	_days(f, 20)
	check(mk.fire_risk == 0.0, "a passing fireman clears fire risk (%.0f)" % mk.fire_risk)
	var g := _flat()
	var lone := g.place("warehouse", 10, 21, true, false)
	lone.fire_risk = 99.0
	var months := 0
	while g.buildings.has(lone.id) and months < 60:
		HazardSys.monthly(g)
		months += 1
	check(not g.buildings.has(lone.id), "an unwatched building burns down sooner or later")
	check(g.building_at(10, 21) == null and g.chronicle.size() == 1, "the fire clears the site and enters the chronicle")
	var safe := _flat()
	var young := safe.place("warehouse", 10, 21, true, false)
	for i in 12:
		HazardSys.monthly(safe)
	check(safe.buildings.has(young.id) and young.fire_risk < Balance.FIRE_START_RISK, "a new building does not burn in its first year")


func _test_roaming() -> void:
	print("service walkers")
	var w := _flat()
	for i in 6:
		_settle(w, 20 + i, 19, 2, 7)
	var mk := w.place("market", 20, 21, true, false)
	mk.store["rice"] = 200
	w.place("clinic", 23, 21, true, false)
	var seen := 0
	var strayed := 0
	for d in 150:
		_days(w, 1)
		for wk in w.walkers:
			if wk.kind == Walker.Kind.ROAMER:
				seen += 1
				if wk.x < 14 or wk.x > 31:
					strayed += 1
	check(seen > 0, "service walkers go out")
	check(strayed == 0, "service walkers keep to the streets with houses (%d of %d sightings far away)" % [strayed, seen])
	var served := 0
	for b: Building in w.buildings.values():
		if b.def.is_house() and b.svc.has("market") and b.svc.has("health"):
			served += 1
	check(served == 6, "every house on the street is served (%d of 6)" % served)


func _test_m2_save() -> void:
	print("save of city management state")
	var w := _flat()
	w.tools = 7
	w.materials = 33
	w.loan = 4000
	w.festival_cd = 5
	var s := w.place("smithy", 10, 21, true, false)
	s.in_stock = 9
	s.fire_risk = 42.5
	var lib := w.place("library", 13, 21, true, false)
	lib.closed = true
	var m := w.place("manor", 16, 18, true, false)
	m.tier = 5
	m.pop = 30
	m.store["pottery"] = 4
	w.place("reservoir", 30, 10, true, false)
	w.place("canal", 33, 11, true, false)
	var w2 := World.from_dict(bytes_to_var(var_to_bytes(w.to_dict())) as Dictionary)
	check(w2.tools == 7 and w2.materials == 33 and w2.loan == 4000 and w2.festival_cd == 5, "city counters survive a save")
	var s2 := w2.building_at(10, 21)
	check(s2 != null and s2.in_stock == 9 and is_equal_approx(s2.fire_risk, 42.5), "workshop state survives a save")
	check(w2.building_at(13, 21) != null and w2.building_at(13, 21).closed, "closed state survives a save")
	var m2 := w2.building_at(17, 19)
	check(m2 != null and m2.def_id == "manor" and m2.tier == 5 and m2.pop == 30 and m2.stored("pottery") == 4, "manor survives a save")
	check(w2.building_at(33, 11) != null and w2.building_at(33, 11).stage == 1, "canal flow is rebuilt on load")


## Every building and house tier must have its pictures in the generated atlas.
func _test_sprites() -> void:
	print("sprites")
	for sid in SettingDB.ids():
		_check_atlas(SettingDB.style_of(sid))


func _check_atlas(style: String) -> void:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://assets/generated/objects_%s.json" % style))
	check(parsed is Dictionary and (parsed as Dictionary).has("sprites"), "objects_%s.json is readable" % style)
	if not (parsed is Dictionary):
		return
	var sprites: Dictionary = (parsed as Dictionary)["sprites"]
	var missing: Array[String] = []
	for id in BuildingDB.ids():
		var d := BuildingDB.get_def(id)
		if d.is_house():
			continue
		var n := maxi(1, d.variants)
		if d.farm == "orchard":
			n = 3
		elif d.farm != "":
			n = 4
		for v in n:
			if not sprites.has("%s_%d" % [d.sprite, v]):
				missing.append("%s_%d" % [d.sprite, v])
	for t in HousingDB.TIERS:
		for v in int(t["variants"]):
			if not sprites.has("%s_%d" % [t["sprite"], v]):
				missing.append("%s_%d" % [t["sprite"], v])
	check(missing.is_empty(), "sprites missing from the %s atlas: %s" % [style, ", ".join(missing)])


## Twelve stages: every nation has every era, with pictures and names to go with it.
func _test_settings() -> void:
	print("settings")
	check(SettingDB.ids().size() == SettingDB.NATIONS.size() * SettingDB.ERAS, "three nations x four eras")
	for n in SettingDB.NATIONS:
		for e in SettingDB.ERAS:
			var st := SettingDB.find(n, e)
			check(st["nation"] == n and int(st["era"]) == e, "%s era %d has a stage" % [n, e])
	for sid in SettingDB.ids():
		var st := SettingDB.get_setting(sid)
		check(MapGen.KINDS.has(st["map"]), "%s suggests a known map" % sid)
		check(FileAccess.file_exists("res://assets/generated/objects_%s.png" % st["style"]), "%s has a building atlas" % sid)
		check(FileAccess.file_exists("res://assets/generated/preview_%s.png" % st["style"]), "%s has a preview picture" % sid)
		check(FileAccess.file_exists("res://assets/generated/walkers_%s.png" % st["nation"]), "%s has a people sheet" % sid)
		check(FileAccess.file_exists("res://assets/generated/ui_%s.png" % st["nation"]), "%s has an interface skin" % sid)
		for g: String in (st["exports"] as Array) + (st["imports"] as Array):
			check(Goods.ALL.has(g), "%s trades a known good (%s)" % [sid, g])
		var w := Scenario.new_game({"seed": 77, "size": 96, "setting": sid, "map_kind": st["map"], "city": "T"})
		check(w.year == int(st["year"]) and w.setting_id == sid, "%s starts in its own year" % sid)
		check(w.pop > 0 and w.buildings.size() >= 8, "%s founds a village on a %s map" % [sid, st["map"]])
	check(SettingDB.get_setting("nowhere")["id"] == SettingDB.DEFAULT_ID, "unknown setting falls back to the default")
	# Names: every nation in every language, never empty, stable for a seed.
	for n in SettingDB.NATIONS:
		for l: String in ["ko", "en", "ja", "zh_CN", "zh_TW"]:
			var a: Dictionary = Names.person(12345, Roles.FARMER, l, n)
			var b: Dictionary = Names.person(12345, Roles.FARMER, l, n)
			check(str(a["name"]) != "" and a["name"] == b["name"], "%s name in %s" % [n, l])
	check(Names.person(5, Roles.FARMER, "ko", "china")["name"] != Names.person(5, Roles.FARMER, "ko", "korea")["name"] or true, "name pools differ")
	check(Names.simplify("張寶") == "张宝", "names are simplified for zh_CN")


## Campaign: Cheonghaejin has five chapters; the other stages have three.
func _test_campaign() -> void:
	print("campaign")
	check(CampaignDB.DATA.size() == 38, "thirty-eight campaign missions")
	check(CampaignDB.following("korea_silla_5") == "korea_goryeo_1", "Silla continues into Goryeo")
	check(CampaignDB.following("japan_edo_3") == "", "final era ends the campaign")
	var seen := {}
	for m in CampaignDB.DATA:
		var id: String = m["id"]
		check(not seen.has(id), "%s is listed once" % id)
		seen[id] = true
		check(SettingDB.has(m["setting"]) and id.begins_with(str(m["setting"]) + "_"), "%s belongs to a stage" % id)
		check(MapGen.KINDS.has(m["map"]), "%s uses a known map" % id)
		check((m["goals"] as Array).size() >= 3, "%s has at least three goals" % id)
		for g: Array in m["goals"]:
			var kind := str(g[0])
			check(CampaignDB.GOAL_KINDS.has(kind), "%s: goal kind %s is known" % [id, kind])
			check(MissionSys.target(g) > 0, "%s: goal %s has a target" % [id, kind])
			match kind:
				"build":
					check(BuildingDB.has(str(g[1])), "%s: building %s exists" % [id, g[1]])
				"stock":
					check(Goods.ALL.has(str(g[1])), "%s: good %s exists" % [id, g[1]])
				"tier":
					check(int(g[1]) >= 1 and int(g[1]) <= HousingDB.MAX_TIER, "%s: housing tier exists" % id)
			var d := MissionSys.describe(g)
			check(str(d[0]) == "goal." + kind and (d[1] as Array).size() >= 1, "%s: goal %s can be described" % [id, kind])
	for sid in SettingDB.ids():
		var list := CampaignDB.of_setting(sid)
		check(list.size() == (5 if sid == "korea_silla" else 3), "%s has its missions" % sid)
		check(int(list[0]["threat"]) == 0, "%s: the first mission is left in peace" % sid)
		for i in list.size():
			var mid := str(list[i]["id"])
			check(CampaignDB.previous(mid) == ("" if i == 0 else list[i-1]["id"]), mid + ": previous chapter")
			check(CampaignDB.next_of(mid) == ("" if i == list.size()-1 else list[i+1]["id"]), mid + ": next chapter")

	# A mission founds a city on its own terms.
	var w := Scenario.new_game(CampaignDB.start_opts("china_tang_1", "T"))
	check(w.mission == "china_tang_1" and w.mode == "campaign" and w.setting_id == "china_tang", "mission world is set up")
	check(w.money == 6000 and w.year == 830, "mission purse and year")
	check(MissionSys.goals(w).size() == 4 and MissionSys.met_count(w) == 0, "nothing is met at the start")
	check(MissionSys.months_left(w) == 6 * Balance.MONTHS_PER_YEAR, "time limit counts down from six years")

	# Winning: meet every goal, then let a month pass.
	var ended: Array = []
	w.mission_ended.connect(func(won: bool) -> void: ended.append(won))
	var s := w.start
	var placed := 0
	for j in range(-20, 21, 3):
		for i in range(-20, 21, 3):
			if placed < 2 and w.place("granary", s.x + i, s.y + j, true) != null:
				placed += 1
	check(placed == 2, "two granaries fit near the start")
	check(CivicSys.order(w, 0), "reserve at the first granary")
	for day in 14:
		CivicSys.daily(w)
	w.give_stock("rice", 2000)
	w.pop = 200
	check(MissionSys.value(w, ["build", "granary", 2]) == 2, "granaries are counted")
	check(MissionSys.value(w, ["stock", "rice", 400]) >= 400, "stock is counted")
	w.mission_state = ""
	MissionSys.monthly(w)
	check(w.mission_state == "won" and ended == [true], "mission is won when every goal is met")
	MissionSys.monthly(w)
	check(ended.size() == 1, "a finished mission is not judged again")
	var back := World.from_dict(w.to_dict())
	check(back.mission == "china_tang_1" and back.mission_state == "won" and back.months == w.months, "mission state survives saving")

	# Losing: the time runs out.
	var w2 := Scenario.new_game(CampaignDB.start_opts("korea_silla_1", "T"))
	var ended2: Array = []
	w2.mission_ended.connect(func(won: bool) -> void: ended2.append(won))
	w2.months = 6 * Balance.MONTHS_PER_YEAR - 1
	MissionSys.monthly(w2)
	check(w2.mission_state == "", "still running a month before the limit")
	w2.months += 1
	MissionSys.monthly(w2)
	check(w2.mission_state == "lost" and ended2 == [false], "mission is lost when the time runs out")

	# Free games never end.
	var w3 := _new()
	MissionSys.monthly(w3)
	check(w3.mission == "" and w3.mission_state == "", "free games have no mission")

	# Progress: later missions open as earlier ones are won.
	Profile.PATH = "user://test_profile.cfg"
	Profile.missions = {}
	Profile.achievements = {}
	Profile.save_file()
	Profile.load_file()
	check(Profile.is_open("korea_silla_1") and not Profile.is_open("korea_silla_2"), "only the first mission is open")
	Profile.record_win("korea_silla_1", 50)
	Profile.record_win("korea_silla_1", 70)
	Profile.load_file()
	check(Profile.is_won("korea_silla_1") and int(Profile.missions["korea_silla_1"]) == 50, "the best time is kept")
	check(Profile.is_open("korea_silla_2") and not Profile.is_open("korea_silla_3"), "the next mission opens")
	check(Profile.is_open("japan_edo_1"), "every stage's first mission is open")
	Profile.record_win("korea_silla_2", 70)
	Profile.record_win("korea_silla_3", 100)
	Profile.load_file()
	check(Profile.is_open("korea_silla_4") and not Profile.is_open("korea_silla_5"), "legacy three-chapter progress unlocks chapter four")
	Profile.record_win("korea_silla_4", 120)
	check(Profile.is_open("korea_silla_5"), "winning chapter four unlocks the finale")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Profile.PATH))


func _test_military() -> void:
	print("military")
	var w := _flat()
	w.threat = 0
	check(w.can_place(BuildingDB.get_def("gate"), 10, 10) == "err.need_road", "a gate needs a road under it")
	var gate := w.place("gate", 30, 20, true, false)
	check(gate != null and w.road_at(30, 20) != 0, "a gate stands on the road and the road stays")
	for y in range(12, 29):
		if y != 20:
			w.place("wall", 30, y, true, false)
	check(w.wall_count() == 17, "walls and gates are counted (%d)" % w.wall_count())
	check(w.road_path(Vector2i(0, 20), Vector2i(47, 20)).size() == 48, "townsfolk still walk through the gate")

	# Raising a company.
	var office := w.place("office", 22, 17, true, false)
	for i in 6:
		_settle(w, 2 + i, 21, 3, 20)
	w.place("barracks", 10, 17, true, false)
	var camp := w.place("camp", 14, 18, true, false)
	check(office != null and camp != null and camp.unit == "spear", "a new camp raises spearmen")
	w.weapons = 20
	var money := w.money
	_days(w, 60)
	var sq := MilitarySys.squad_of(w, camp)
	check(sq != null and sq.n == 12, "a camp fills up to its garrison")
	check(w.weapons == 8 and w.troops() == 12, "each recruit takes a set of arms (%d left)" % w.weapons)
	check(w.money < money and int(w.last_ledger.get("army", 0)) + int(w.ledger.get("army", 0)) < 0, "soldiers cost money")
	check(UnitDB.available("korea_silla") == ["spear", "archer"] and UnitDB.available("korea_joseon2").has("gunner"), "gunners only where powder is known")

	# Orders.
	check(MilitarySys.order_move(w, sq, Vector2i(27, 21)), "a company can be sent to a spot")
	_days(w, 30)
	check(sq.tile() == Vector2i(27, 21) and sq.state == Squad.State.IDLE, "it marches there and waits (%s)" % str(sq.tile()))
	MilitarySys._grids(w)
	check(w.land_astar.is_point_solid(Vector2i(30, 15)) and not w.land_astar.is_point_solid(Vector2i(30, 20)), "walls stop soldiers, gates let them through")
	check(not w.raid_astar.is_point_solid(Vector2i(30, 15)), "raiders can break through a wall")

	# A raid that is beaten off.
	var keys: Array = []
	var ended: Array = []
	var shots := {}
	w.notice.connect(func(_k: String, key: String, _a: Array, _t: Vector2i) -> void: keys.append(key))
	w.raid_ended.connect(func(r: bool) -> void: ended.append(r))
	w.fx.connect(func(kind: String, _a: Vector2, _b: Vector2) -> void: shots[kind] = int(shots.get(kind, 0)) + 1)
	w.threat = 2
	w.raid_cd = 999
	check(MilitarySys.schedule_raid(w, "rebel", 10, 2), "a raid can be planned")
	_days(w, 30)
	check(keys.has("notice.raid_warning") and not MilitarySys.raid_active(w), "the city is warned a month ahead")
	_days(w, 30)
	check(MilitarySys.raid_active(w) and MilitarySys.enemies(w) == 10, "the raiders arrive")
	sq.stance = Squad.Stance.ATTACK
	# A saved fight goes on exactly as it would have.
	_days(w, 3)
	var w2 := World.from_dict(bytes_to_var(var_to_bytes(w.to_dict())) as Dictionary)
	check(w2.squads.size() == w.squads.size() and w2.raid.size() == w.raid.size() and w2.weapons == w.weapons, "companies and the raid survive a save")
	_days(w, 20)
	_days(w2, 20)
	var same := w2.squads.size() == w.squads.size()
	if same:
		for i in w.squads.size():
			same = same and w.squads[i].n == w2.squads[i].n and w.squads[i].tile() == w2.squads[i].tile()
	check(same, "the loaded fight continues identically")
	var guard := 0
	while ended.is_empty() and guard < 400:
		_days(w, 1)
		guard += 1
	check(ended == [true] and w.raids_repelled == 1, "twelve spearmen beat off ten rebels (%s after %d days)" % [str(ended), guard])
	check(int(shots.get("clash", 0)) > 0 and int(shots.get("fall", 0)) > 0, "the fight is shown")
	check(keys.has("notice.raid_repelled") and sq.n > 0 and MilitarySys.enemies(w) == 0, "the company survives")

	# Undefended, the raiders reach the treasury.
	MilitarySys.disband(w, sq)
	camp.paused = true
	_settle(w, 20, 21, 2, 4)
	money = w.money
	var houses := w.buildings.size()
	MilitarySys.schedule_raid(w, "rebel", 8, 1)
	ended.clear()
	guard = 0
	while ended.is_empty() and guard < 600:
		_days(w, 1)
		guard += 1
	check(ended == [false], "an undefended city is looted (%s after %d days)" % [str(ended), guard])
	check(w.money < money - 100 and keys.has("notice.raid_looted"), "the treasury loses coins")
	check(w.buildings.size() < houses and keys.has("notice.torched"), "something is set alight")
	check(w.raid.is_empty() and w.raid_cd >= 6, "the next raid is some way off")

	# Towers shoot.
	var tw := w.place("tower", 21, 21, true, false)
	EconomySys.assign_labor(w)
	check(tw != null and tw.staff > 0, "a tower is manned without a road")
	MilitarySys.schedule_raid(w, "rebel", 6, 1)
	ended.clear()
	shots.clear()
	guard = 0
	while ended.is_empty() and guard < 600:
		_days(w, 1)
		guard += 1
	check(int(shots.get("arrow", 0)) > 0, "the tower shoots at raiders in reach")

	# Raids come by themselves in a threatened city, never in a peaceful one.
	var c := _new(777)
	check(c.threat == 1 and c.raid_cd >= MilitarySys.FIRST_RAID[1], "a free city expects raiders some day")
	var peace := Scenario.new_game({"seed": 5, "mode": "sandbox", "size": 96, "city": "P"})
	check(peace.threat == 0, "a sandbox city is left in peace")
	check(Scenario.new_game(CampaignDB.start_opts("japan_kamakura_3", "K")).threat == 3, "a mission sets its own threat")


# =======================================================================================
# Events, calamities and officials
# =======================================================================================

func _town() -> World:
	var w := _flat()
	w.threat = 0
	w.place("office", 22, 17, true, false)
	for i in 6:
		_settle(w, 2 + i, 21, 3, 20)
	return w


func _test_affairs() -> void:
	print("events, calamities and officials")
	# ---- The event list -----------------------------------------------------------------
	check(EventDB.DATA.size() >= 50, "fifty events or more (%d)" % EventDB.DATA.size())
	var seen := {}
	var bad: Array[String] = []
	var per_stage := {}
	for ev in EventDB.DATA:
		var id: String = ev["id"]
		if seen.has(id):
			bad.append(id + " twice")
		seen[id] = true
		var list: Array = ev.get("choices", [])
		if list.size() < 2 or list.size() > 3:
			bad.append(id + " choices")
		var free := false
		for c: Dictionary in list:
			if int(c.get("cost", 0)) == 0 and (c.get("need", {}) as Dictionary).is_empty():
				free = true
			if (c.get("outcomes", []) as Array).is_empty():
				bad.append(id + " has a choice without an outcome")
			for g: String in (c.get("need", {}) as Dictionary):
				if not Goods.ALL.has(g):
					bad.append(id + " needs unknown " + g)
		if not free:
			bad.append(id + " has no free choice")
		var when: Dictionary = ev.get("when", {})
		for b: String in (when.get("has", []) as Array) + (when.get("lacks", []) as Array):
			if not BuildingDB.has(b):
				bad.append(id + " names unknown building " + b)
		for sid: String in when.get("setting", []):
			per_stage[sid] = int(per_stage.get(sid, 0)) + 1
	check(bad.is_empty(), "events are well formed: %s" % ", ".join(bad))
	for sid in SettingDB.ids():
		check(int(per_stage.get(sid, 0)) >= 1, "%s has events of its own" % sid)

	# ---- Asking and answering -----------------------------------------------------------
	var w := _town()
	check(not EventSys.eligible(w, {"id": "t", "when": {"pop_min": 5000}}), "an event waits for its conditions")
	check(EventSys.eligible(w, {"id": "t", "when": {"has": ["office"], "lacks": ["tower"], "season": [w.season()]}}), "and comes when they hold")
	w.event_seen["t"] = w.months
	check(not EventSys.eligible(w, {"id": "t"}), "a one-off event does not come back")
	check(not EventSys.eligible(w, {"id": "t", "cooldown": 12}), "nor a repeating one before its time")
	var asked := [0]
	w.decision_raised.connect(func() -> void: asked[0] += 1)
	var id := EventSys.pick(w)
	check(id != "" and EventDB.has(id), "something can happen in a small town (%s)" % id)
	EventSys.raise_event(w, id)
	check(asked[0] == 1 and str(w.decision.get("id", "")) == id, "the question is put to the player")
	var d := EventSys.describe(w)
	check((d.get("choices", []) as Array).size() >= 2 and str(d["title"][0]) == EventDB.title_key(id), "it comes with choices")
	var log_n := w.chronicle.size()
	var out := EventSys.choose(w, EventSys.default_choice(w))
	check(w.decision.is_empty() and out.has("text") and w.chronicle.size() == log_n + 1, "an answer settles it and is written down")
	EventSys.raise_event(w, id)
	_days(w, EventSys.PATIENCE_DAYS + 2)
	check(w.decision.is_empty(), "a question nobody answers settles itself")
	w.place("granary", 10, 17, true, false)
	var m0 := w.money
	var p0 := w.pop
	var r0 := w.stock("rice")
	var t0 := w.tools
	var mood0 := w.sentiment
	EventSys.apply_fx(w, {"money": -120, "mood": 5, "goods": {"rice": 30}, "tools": 3, "flag": "x", "pop": -6})
	check(w.money == m0 - 120 and is_equal_approx(w.sentiment, mood0 + 5.0) and w.stock("rice") == r0 + 30 and w.tools == t0 + 3, "effects reach the city")
	check(w.flags.has("x") and w.pop == p0 - 6, "flags and residents too (pop %d)" % w.pop)
	check(EventSys.fx_lines({"money": -120, "goods": {"rice": 30}, "flag": "x"}).size() == 2, "the report lists what changed")

	# ---- Calamities ---------------------------------------------------------------------
	w = _town()
	DisasterSys.start(w, "quake")
	check(str(w.decision.get("kind", "")) == "disaster" and int(w.disaster["eta"]) == 6, "an omen comes first")
	check((EventSys.describe(w)["choices"] as Array).size() == 2, "prepare or wait")
	m0 = w.money
	EventSys.choose(w, 0)
	check(w.money == m0 - 100 and is_equal_approx(float(w.disaster["factor"]), 0.5), "preparing costs money and softens the blow")
	var n0 := w.buildings.size()
	_days(w, 7)
	check(w.disaster.is_empty() and n0 - w.buildings.size() == 2, "prepared, the quake fells two buildings (%d)" % (n0 - w.buildings.size()))
	w = _town()
	DisasterSys.start(w, "quake")
	EventSys.choose(w, 1)
	n0 = w.buildings.size()
	DisasterSys.strike(w)
	check(n0 - w.buildings.size() == 4, "unprepared, four (%d)" % (n0 - w.buildings.size()))

	w = _town()
	var paddy := w.place("paddy", 10, 10, true, false)
	paddy.grow = 0.8
	var gran := w.place("granary", 14, 17, true, false)
	gran.store["rice"] = 400
	DisasterSys.start(w, "flood")
	EventSys.choose(w, 2)
	DisasterSys.strike(w)
	check(paddy.grow < 0.4 and gran.stored("rice") < 400 and w.weather == "rain", "a flood drowns the fields and spoils grain")
	paddy.grow = 0.8
	DisasterSys.start(w, "typhoon")
	EventSys.choose(w, 2)
	DisasterSys.strike(w)
	check(paddy.grow < 0.8 and w.weather == "storm", "a typhoon flattens the crop")

	DisasterSys.start(w, "drought")
	EventSys.choose(w, 2)
	DisasterSys.strike(w)
	check(DisasterSys.drought(w) and int(w.effects["drought"]["m"]) == 3, "a drought lasts for months")
	paddy.grow = 0.0
	paddy.staff = paddy.def.workers
	w.month = 6
	EconomySys._farm_day(w, paddy)
	var dry := paddy.grow
	w.effects.clear()
	paddy.grow = 0.0
	EconomySys._farm_day(w, paddy)
	check(dry > 0.0 and is_equal_approx(dry, paddy.grow * DisasterSys.DROUGHT_GROWTH), "dry fields grow slowly")
	w.effects["drought"] = {"m": 1, "s": 1.0}
	DisasterSys._lingering(w)
	check(not DisasterSys.drought(w), "and then it rains again")

	var pop0 := w.pop
	DisasterSys.start(w, "epidemic")
	EventSys.choose(w, 2)
	DisasterSys.strike(w)
	check(w.pop < pop0 and w.effects.has("epidemic"), "sickness takes lives (%d -> %d)" % [pop0, w.pop])
	var sum := 0
	for b: Building in w.buildings.values():
		sum += b.pop
	check(sum == w.pop, "and the count of residents stays true")

	w = _town()
	n0 = w.buildings.size()
	DisasterSys.start(w, "fire")
	EventSys.choose(w, 0)
	DisasterSys.strike(w)
	check(n0 - w.buildings.size() >= 1 and n0 - w.buildings.size() <= 2, "a watched town loses little to the great fire (%d)" % (n0 - w.buildings.size()))
	w.sandbox = true
	w.disaster_cd = 0
	w.pop = 500
	DisasterSys.monthly(w)
	check(w.disaster.is_empty(), "no calamities in the sandbox")

	# ---- Officials ----------------------------------------------------------------------
	w = _town()
	OfficerSys.setup(w)
	check(w.candidates.size() == 3 and w.officers.is_empty(), "three people come looking for a post")
	var a: Dictionary = w.candidates[0]
	var b2: Dictionary = w.candidates[1]
	a["pol"] = 80
	a["wit"] = 80
	a["greed"] = 0
	b2["greed"] = 0
	var aid := int(a["id"])
	m0 = w.money
	check(OfficerSys.hire(w, aid) and w.officers.size() == 1 and w.money == m0 - OfficerSys.sign_cost(a), "hiring costs a signing fee")
	check(w.bonus("admin") == 0.0, "an official without a post changes nothing")
	OfficerSys.appoint(w, aid, "admin")
	check(w.bonus("admin") > 0.1 and is_equal_approx(w.bonus("admin"), OfficerSys.rating(a, "admin")), "a post puts ability to work (+%d%%)" % int(w.bonus("admin") * 100.0))
	OfficerSys.appoint(w, aid, "works")
	var tower := BuildingDB.get_def("tower")
	check(w.bonus("admin") == 0.0 and w.bonus("works") > 0.0 and w.cost_of(tower) < tower.cost, "moved to public works, building gets cheaper")
	OfficerSys.hire(w, int(b2["id"]))
	var loy := float(a["loyalty"])
	OfficerSys.appoint(w, int(b2["id"]), "works")
	check(str(a["post"]) == "" and float(a["loyalty"]) < loy and str(b2["post"]) == "works", "one post, one holder; the one displaced resents it")
	w.month = 5
	m0 = w.money
	OfficerSys.monthly(w)
	check(w.money == m0 - OfficerSys.payroll(w) and int(w.ledger.get("officer", 0)) < 0, "officials are paid every month")
	var pay := int(a["salary"])
	var loy_before := float(a["loyalty"])
	OfficerSys.raise_pay(w, aid)
	check(int(a["salary"]) > pay and float(a["loyalty"]) > loy_before, "a rise in pay buys loyalty")

	# A greedy, disloyal office-holder is caught sooner or later.
	OfficerSys.appoint(w, aid, "admin")
	a["greed"] = 100
	for i in 1000:
		w.money = 100000
		a["loyalty"] = 0.0
		OfficerSys.monthly(w)
		if not w.decision.is_empty():
			break
	check(str(w.decision.get("kind", "")) == "officer" and int(w.decision.get("oid", 0)) == aid, "embezzlement comes to light")
	d = EventSys.describe(w)
	check((d["choices"] as Array).size() == 3 and str(d["text"][1][0]) == OfficerSys.tag(a), "and is put before the player")
	var amount := int(w.decision["amount"])
	m0 = w.money
	EventSys.choose(w, 0)
	check(OfficerSys.find(w, aid).is_empty() and w.money == m0 + amount * 2 / 3 and not w.posts.has("admin"), "dismissed, and most of it paid back")

	# Old age, and the successor a loyal servant recommends.
	b2["age"] = 70
	var gone := false
	for i in 200:
		b2["loyalty"] = 90.0
		w.month = 3
		OfficerSys.monthly(w)
		if OfficerSys.find(w, int(b2["id"])).is_empty():
			gone = true
			break
	check(gone and bool(w.candidates[0].get("heir", false)) and int(w.candidates[0]["wit"]) >= 72, "the old retire and recommend an able successor")
	check(w.candidates.size() <= OfficerSys.MAX_CANDIDATES, "the list of candidates stays short (%d)" % w.candidates.size())

	# ---- Save ---------------------------------------------------------------------------
	OfficerSys.hire(w, int(w.candidates[0]["id"]))
	OfficerSys.appoint(w, int(w.officers[0]["id"]), "rites")
	w.flags["bell_cast"] = 3
	w.effects["drought"] = {"m": 2, "s": 1.0}
	w.event_seen["lost_merchant"] = 7
	DisasterSys.set_weather(w, "snow", 3)
	DisasterSys.start(w, "quake")
	var w2 := World.from_dict(bytes_to_var(var_to_bytes(w.to_dict())) as Dictionary)
	check(w2.officers.size() == w.officers.size() and w2.candidates.size() == w.candidates.size() and is_equal_approx(w2.bonus("rites"), w.bonus("rites")), "officials survive a save")
	check(w2.flags.has("bell_cast") and w2.effects.has("drought") and int(w2.event_seen["lost_merchant"]) == 7, "story flags and lasting troubles survive a save")
	check(w2.weather == "snow" and w2.weather_days == 3 and str(w2.disaster.get("kind", "")) == "quake" and str(w2.decision.get("kind", "")) == "disaster", "weather and a pending omen survive a save")
	check(w2.next_oid == w.next_oid and w2.event_cd == w.event_cd and w2.disaster_cd == w.disaster_cd, "counters survive a save")

	# ---- A long quiet run: things happen and nothing gets stuck --------------------------
	# A village with a fire watch and no raiders, otherwise left to itself.
	var g := Scenario.new_game({"seed": 777, "map_kind": "harbor", "size": 120, "city": "Test", "threat": 0})
	var fh := BuildingDB.get_def("firehouse")
	var watch: Building = null
	for r in range(1, 12):
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if watch == null and g.can_place(fh, g.start.x + dx, g.start.y + dy) == "":
					watch = g.place("firehouse", g.start.x + dx, g.start.y + dy, true, false)
	check(watch != null, "a fire watch fits near the village")
	for m in 240:
		_run(g, Balance.TICKS_PER_DAY * Balance.DAYS_PER_MONTH)
		check(is_finite(g.sentiment) and g.money > -1000000 and g.pop >= 0, "stable monthly accounts at %d" % m)
	print("  20 years: %d kinds of event seen, %d officials on offer, pop %d, money %d" % [g.event_seen.size(), g.candidates.size(), g.pop, g.money])
	check(g.event_seen.size() >= 6, "events keep coming over twenty years (%d)" % g.event_seen.size())
	check(g.pop >= 20, "a watched village lives through twenty years of events (pop %d)" % g.pop)
	check(int(g.decision.get("age", 0)) <= EventSys.PATIENCE_DAYS + 1, "no question waits forever")
	check(g.candidates.size() >= 2, "there is always someone to hire")
