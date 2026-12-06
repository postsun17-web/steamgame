extends SceneTree
## Deterministic campaign playtest. Only paid placements, player choices and normal ticks.
## godot --headless --path . -s res://tests/campaign_play.gd -- [chapter number]

var verbose := false


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	verbose = args.has("verbose")
	var ok := _check_starts() if args.is_empty() or args.has("all") else true
	for chapter in range(1, 6):
		if not args.is_empty() and not args.has(str(chapter)) and not args.has("all"):
			continue
		var id := "korea_silla_%d" % chapter
		if not CampaignDB.has(id) or not _play(id, chapter):
			printerr("Failed campaign: ", id)
			ok = false
	quit(0 if ok else 1)


func _check_starts() -> bool:
	var checked := 0
	for sid in SettingDB.ids():
		var free := Scenario.new_game({"setting": sid, "seed": 828, "mode": "free"})
		if free.setting_id != sid or free.mission != "" or free.pop <= 0:
			printerr("Cannot found a custom city in ", sid)
			return false
		for mission in CampaignDB.of_setting(sid):
			var mid := str(mission["id"])
			var w := Scenario.new_game(CampaignDB.start_opts(mid, "Campaign"))
			for tick in Balance.TICKS_PER_DAY:
				w.step()
			var restored := World.from_dict(w.to_dict())
			if restored.mission != mid or restored.setting_id != sid or restored.pop <= 0 or restored.sandbox:
				printerr("Invalid initial save for ", mid)
				return false
			checked += 1
	print("Custom starts ", SettingDB.ids().size(), ", campaign starts and reloads ", checked)
	return checked == 38


func _place(w: World, kind: String, near: Vector2i) -> Building:
	var d := BuildingDB.get_def(kind)
	if not w.can_afford(w.cost_of(d), d.wood, d.stone):
		return null
	for r in range(19):
		for y in range(near.y - r, near.y + r + 1):
			for x in range(near.x - r, near.x + r + 1):
				if maxi(absi(x - near.x), absi(y - near.y)) != r:
					continue
				if w.can_place(d, x, y) != "":
					continue
				if d.needs_road and not Scenario._touches_road(w, x, y, d.size, 2 if d.is_house() else 1):
					continue
				return w.place(kind, x, y)
	return null


func _roads(w: World) -> void:
	# Leave room between the streets for workshops, courtyards and the festival square.
	var s := w.start
	for i in range(-12, 13):
		for j in [-10, -5, 0, 5, 10]:
			for t: Vector2i in [s + Vector2i(i, j), s + Vector2i(j, i)]:
				if w.terrain_at(t.x, t.y) == Terrain.FOREST and t.distance_to(s) <= 9:
					w.clear_forest(t.x, t.y)
				w.place_road(t.x, t.y)


func _settle(w: World, chapter: int) -> void:
	var s := w.start
	_roads(w)
	for kind in ["guardpost", "clinic", "market", "well", "firehouse"]:
		_place(w, kind, s)
	if chapter > 1:
		if chapter == 4:
			_place(w, "shipyard", s)
		for kind in ["tradepost", "weaver", "weaver", "weaver", "pottery", "lumber", "lumber"]:
			_place(w, kind, s)
		for g in Goods.ALL:
			TradeSys.set_policy(w, g, TradeSys.MODE_NONE, 0)
		TradeSys.set_policy(w, "cloth", TradeSys.MODE_EXPORT, 0)
		TradeSys.set_policy(w, "wood", TradeSys.MODE_IMPORT, 60)
	for dx in [-4, 4]:
		for dy in [-4, 4]:
			_place(w, "well", s + Vector2i(dx, dy))
	for i in (20 if chapter == 1 else 65):
		_place(w, "house", s)


func _develop(w: World, chapter: int, m: int) -> void:
	# Supply the growing town with food, exporting textiles to fund new work.
	if m == 3:
		if chapter == 3:
			_place(w, "temple", w.start)
		if chapter == 5:
			_place(w, "plaza", w.start)
		for i in 3:
			_place(w, "tower", w.start)
		for kind in ["firehouse", "market", "clinic", "guardpost", "foodstore", "tradepost", "weaver", "weaver"]:
			_place(w, kind, w.start)
		TradeSys.set_policy(w, "rice", TradeSys.MODE_IMPORT, 500)
	if m == 5:
		for i in 10:
			_place(w, "ranch", w.start)
	if m > 5 and m % 3 == 0:
		for kind in ["ranch", "market", "weaver", "tradepost", "lumber"]:
			_place(w, kind, w.start)
	if chapter < 3:
		return
	if m == 2:
		TradeSys.set_policy(w, "pottery", TradeSys.MODE_EXPORT, 0)
		TradeSys.set_policy(w, "stone", TradeSys.MODE_IMPORT, 32)
		TradeSys.set_policy(w, "wood", TradeSys.MODE_EXPORT, 80)
		_place(w, "lumber", w.start)
		_place(w, "lumber", w.start)
	if m > 3:
		var special := {3:"temple", 4:"shipyard", 5:"plaza"}
		var kind := str(special[chapter])
		if MissionSys.value(w, ["build", kind, 1]) == 0:
			_place(w, kind, w.start)
	if chapter == 4:
		if w.ships.size() < 2:
			TradeSys.build_ship(w, "merchant")
		for ship: Dictionary in w.ships:
			if ship["dest"] == "":
				TradeSys.assign(w, ship["id"], "yangzhou" if ship["id"] % 2 else "guangzhou")
	if chapter == 5:
		# Unload building stone before filling all of the incoming capacity with rice.
		if m < 10:
			TradeSys.set_policy(w, "rice", TradeSys.MODE_NONE, 0)
		else:
			TradeSys.set_policy(w, "rice", TradeSys.MODE_IMPORT, 500)
		if w.stock("stone") >= 12 and MissionSys.value(w, ["build", "tower", 1]) < 8:
			_place(w, "tower", MilitarySys.raid_goal(w))
		if w.festivals < 2:
			w.hold_festival()
		if CourtSys.can_deliver(w):
			CourtSys.deliver(w)


func _play(id: String, chapter: int) -> bool:
	var w := Scenario.new_game(CampaignDB.start_opts(id, "Campaign"))
	_settle(w, chapter)
	for m in MissionSys.months_left(w):
		_develop(w, chapter, m)
		for tick in Balance.DAYS_PER_MONTH * Balance.TICKS_PER_DAY:
			if not w.decision.is_empty():
				EventSys.choose(w, 0 if w.decision["kind"] == "court" else EventSys.default_choice(w))
			w.step()
		var results: Array[int] = []
		for goal: Array in MissionSys.goals(w):
			results.append(MissionSys.value(w, goal))
		if verbose and (m < 20 or m % 6 == 0):
			print("%d: goals %s pop %d sent %.1f money %d food %d wood %d staff %d/%d trade %d" % [w.months, results, w.pop, w.sentiment, w.money, w.food_total(), w.stock("wood"), w.employed, w.jobs, w.trade_total])
		if w.mission_state != "":
			print(id, " ", w.mission_state, " in month ", w.months, " goals ", results)
			var saved := World.from_dict(w.to_dict())
			return saved.mission_state == "won" and MissionSys.met_count(saved) == MissionSys.goals(saved).size()
	return false
