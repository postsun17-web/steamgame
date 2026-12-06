extends SceneTree
## Deterministic campaign playtest. Only paid placements, player choices and normal ticks.
## With no filters, smoke-test 12 custom starts and campaign reloads, then play all 38.
## Pass mission IDs, setting IDs, Silla chapter numbers or stage1/2/3 (other settings).
## Use "starts" to check just new games and reloads. "verbose" prints progress.
const Governor = preload("res://tests/campaign_governor.gd")

var verbose := false
var limit := 0


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	verbose = args.has("verbose")
	var opts := Array(args)
	opts.erase("verbose")
	for arg in args:
		if arg.begins_with("limit="):
			limit = int(arg.trim_prefix("limit="))
			opts.erase(arg)
	opts.erase("survey")
	var all := opts.is_empty() or opts.has("all")
	if opts.has("starts"):
		quit(0 if _check_starts() else 1)
		return
	var ok := _check_starts() if all else true
	var passed := 0
	var count := 0
	for mission in CampaignDB.DATA:
		var id := str(mission["id"])
		var sid := str(mission["setting"])
		var chapter := CampaignDB.number(id)
		var alias := str(chapter) if sid == "korea_silla" else "stage%d" % chapter
		if not all and not opts.has(id) and not opts.has(sid) and not opts.has(alias):
			continue
		count += 1
		if _play(id, chapter):
			passed += 1
		else:
			printerr("Failed campaign: ", id)
			ok = false
	print("Campaign playthroughs: %d / %d" % [passed, count])
	quit(0 if ok and count > 0 else 1)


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
	if w.mission == "korea_silla_2":
		# Reserve the small central plots before the housing block fills them.
		w.take_loan()
		for i in 3:
			_place(w, "tower", MilitarySys.raid_goal(w))
		TradeSys.set_policy(w, "stone", TradeSys.MODE_IMPORT, 24)
	for dx in [-4, 4]:
		for dy in [-4, 4]:
			_place(w, "well", s + Vector2i(dx, dy))
	for i in (20 if chapter == 1 else 65):
		_place(w, "house", s)


func _cheonghaejin(w: World, m: int) -> void:
	w.wage = 24
	w.tax_rate = 2
	if m >= 2:
		TradeSys.set_policy(w, "wood", TradeSys.MODE_NONE, 0)
		TradeSys.set_policy(w, "rice", TradeSys.MODE_IMPORT, 10 if m < 5 else 32)
	if m == 3:
		for kind in ["tradepost", "weaver", "weaver", "market", "clinic"]:
			_place(w, kind, w.start)
	if m == 5:
		for kind in ["weaver", "weaver", "ranch", "ranch"]:
			_place(w, kind, w.start)
	var towers := MissionSys.value(w, ["build", "tower", 1])
	if towers < 8 and m >= 2:
		for i in 8 - towers:
			if _place(w, "tower", MilitarySys.raid_goal(w)) == null:
				break
	if towers >= 8:
		TradeSys.set_policy(w, "stone", TradeSys.MODE_NONE, 0)
	if w.food_total() < 160 and w.money >= 300:
		CivicSys.order(w, 0)
	if m >= 8 and w.loan > 0 and w.money >= Balance.LOAN_UNIT + 1000:
		w.repay_loan()


func _develop(w: World, chapter: int, m: int) -> void:
	if w.mission == "korea_silla_2":
		_cheonghaejin(w, m)
		return
	# Supply the growing town with food, exporting textiles to fund new work.
	if m == 3:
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
		var kind := "shipyard"
		if MissionSys.value(w, ["build", kind, 1]) == 0:
			_place(w, kind, w.start)
	if chapter == 4:
		if w.ships.size() < 2:
			TradeSys.build_ship(w, "merchant")
		for ship: Dictionary in w.ships:
			if ship["dest"] == "":
				TradeSys.assign(w, ship["id"], "yangzhou" if ship["id"] % 2 else "guangzhou")


func _play(id: String, chapter: int) -> bool:
	var w := Scenario.new_game(CampaignDB.start_opts(id, "Campaign"))
	var pilot: Governor = null
	if w.setting_id == "korea_silla" and chapter in [1, 2, 4]:
		_settle(w, chapter)
	else:
		pilot = Governor.new(w)
	for m in MissionSys.months_left(w):
		if pilot == null:
			if int(w.civic.get("done", 0)) < chapter:
				CivicSys.order(w, 0)
			_develop(w, chapter, m)
		else:
			pilot.act(m)
		if MissionSys.can_advance_event(w):
			MissionSys.advance_event(w)
		for tick in Balance.DAYS_PER_MONTH * Balance.TICKS_PER_DAY:
			if pilot != null and tick % (Balance.TICKS_PER_DAY * 5) == 0:
				pilot.supplies()
			if not w.decision.is_empty():
				EventSys.choose(w, 0 if w.decision["kind"] == "court" else EventSys.default_choice(w))
			w.step()
		var results: Array[int] = []
		for goal: Array in MissionSys.goals(w):
			results.append(MissionSys.value(w, goal))
		if verbose and (m < 20 or m % 6 == 0):
			print("%d: goals %s pop %d sent %.1f money %d food %d wood %d staff %d/%d trade %d" % [w.months, results, w.pop, w.sentiment, w.money, w.food_total(), w.stock("wood"), w.employed, w.jobs, w.trade_total])
		# Don't let a later win conceal a depleted treasury or an empty food
		# reserve in this scenario. This is a playtest check, not a game goal.
		if id == "korea_silla_2" and (w.money < 0 or w.food_total() <= 0):
			printerr(id, " month ", w.months, " money ", w.money, " food ", w.food_total())
			return false
		if limit > 0 and w.months >= limit and w.mission_state == "":
			print(id, " unfinished ", w.months, " goals ", results, " money ", w.money, " wood ", w.stock("wood"), " food ", w.food_total(), " mood ", int(w.sentiment), " pop ", w.pop)
			return false
		if w.mission_state != "":
			print(id, " ", w.mission_state, " in month ", w.months, " goals ", results)
			var saved := World.from_dict(w.to_dict())
			return (w.mission_state == "won" and saved.mission_state == "won"
				and saved.mission == id and not saved.sandbox
				and MissionSys.met_count(saved) == MissionSys.goals(saved).size())
	return false
