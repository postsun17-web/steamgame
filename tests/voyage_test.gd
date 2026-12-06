extends SceneTree
## godot --headless --path . -s res://tests/voyage_test.gd
## Omit --headless and add -- --shots to capture the chart tabs in .shots/.

var checks := 0
var failures := 0


func _init() -> void:
	_run.call_deferred()


func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL: ", message)


func _run() -> void:
	_stages()
	_voyage()
	_city_days()
	_visitors()
	_requests()
	_fleet()
	# UI exercises finish more quickly than a sound effect on the dummy audio driver.
	# Disable playback in this process only, leaving the user's volume settings alone.
	root.get_node("Sfx").get("events").clear()
	for locale: String in ["ko", "en", "ja", "zh_CN", "zh_TW"]:
		root.get_node("Lang").set("locale", locale)
		await _chart(locale)
	print("VOYAGES: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)


func _copy(w: World) -> World:
	return World.from_dict(bytes_to_var(var_to_bytes(w.to_dict())))


func _stages() -> void:
	for st in SettingDB.DATA:
		var w := Scenario.new_game({"setting": st.id, "map_kind": st.map, "size": 100, "seed": 828})
		var h := TradeSys.home(w)
		check(PortDB.has(h) and not TradeSys.port_open(w, h), st.id + " home")
		check(w.known_ports.size() == 3 and not w.dens.is_empty(), st.id + " starting chart")
		for g: String in st.exports:
			check(TradeSys.policy(w, g).mode == TradeSys.MODE_EXPORT, st.id + " export " + g)
		for p in TradeSys.ports(w):
			check(TradeSys.port_open(w, p.id) and PortDB.distance(h, p.id) > 0, h + " to " + p.id)
			for g: String in p.sells:
				check(TradeSys.buy_price(w, p.id, g) > 0, p.id + " sells " + g)
		var old := w.to_dict().duplicate(true)
		for key in ["ships", "trade_policy", "known_ports", "dens", "request_cd"]:
			old.erase(key)
		var loaded := World.from_dict(old)
		check(loaded.known_ports == w.known_ports and not loaded.dens.is_empty() and loaded.trade_policy == w.trade_policy, st.id + " pre-trade save")
		check(w.rng.state == loaded.rng.state, "migration preserves the city RNG")


func _harbour() -> World:
	var w := World.new()
	w.init_map(40, 36)
	w.terrain.fill(Terrain.GRASS)
	w.rng.seed = 77
	w.threat = 1
	w.money = 6000
	for y in range(24, 36):
		for x in 40:
			w.terrain[w.idx(x, y)] = Terrain.SHALLOW
	for x in 40:
		w.place_road(x, 20, Terrain.ROAD_DIRT, true)
	w.entry = Vector2i(0, 20)
	w.place("warehouse", 10, 21, true, false)
	w.place("dock", 5, 24, true, false)
	var yard := w.place("shipyard", 14, 21, true, false)
	w.recompute_layout()
	yard.staff = 6
	w.give_stock("wood", 250)
	TradeSys.setup(w)
	return w


func _voyage() -> void:
	var w := _harbour()
	w.dens.clear()
	w.trade_policy.clear()
	w.give_stock("pottery", 90)
	TradeSys.set_policy(w, "pottery", TradeSys.MODE_EXPORT, 40)
	TradeSys.set_policy(w, "tea", TradeSys.MODE_IMPORT, 15)
	check(TradeSys.build_ship(w, "merchant"), "commission a merchant")
	check(w.money == 5500 and w.stock("wood") == 200, "yard costs")
	check(TradeSys.can_build(w, "merchant") == "err.yard_busy", "one slip per yard")
	check(not TradeSys.assign(w, 1, "nagasaki"), "closed port cannot be assigned")
	w.known_ports.erase("yangzhou")
	check(TradeSys.assign(w, 1, "yangzhou"), "assign a port before launch")
	for day in 51:
		TradeSys.daily(w)
	var s := TradeSys.find(w, 1)
	check(s.state == "out" and s.cargo.get("pottery") == 50 and w.stock("pottery") == 40, "reserve stock stays in town")
	check(not TradeSys.sell_ship(w, 1), "cannot sell an absent ship")
	TradeSys.assign(w, 1, "")
	check(s.dest == "yangzhou", "a new order cannot teleport a ship or erase its cargo")
	var other := _copy(w)
	for day in 120:
		TradeSys.daily(w)
		TradeSys.daily(other)
	check(s.state == "home" and s.dest == "" and s.trips == 1, "finish the current voyage then stop")
	check(TradeSys.known(w, "yangzhou") and not TradeSys.known(w, ""), "discover a real port")
	check(w.trade_total > 0 and w.stock("tea") > 0, "sales and imports")
	check(w.money == 5500 + int(s.earned), "per-ship balance agrees with treasury")
	check(w.ships == other.ships and w.voyage_log == other.voyage_log and w.money == other.money, "saved voyage replay")
	check(TradeSys.sell_ship(w, 1) and w.ships.is_empty(), "sell after returning")


func _city_days() -> void:
	var w := _harbour()
	w.place("office", 19, 17, true, false)
	for i in 7:
		var house := w.place("house", 2 + i, 21, true, false)
		house.tier = 3
		house.pop = 18
		house.store["rice"] = 350
	w.recompute_layout()
	EconomySys.assign_labor(w)
	w.dens.clear()
	w.trade_policy.clear()
	w.give_stock("cloth", 80)
	TradeSys.set_policy(w, "cloth", TradeSys.MODE_EXPORT, 20)
	check(TradeSys.build_ship(w, "merchant") and TradeSys.assign(w, 1, "tamna"), "staffed town commissions a ship")
	for i in 53 * Balance.TICKS_PER_DAY:
		w.step()
	var other := _copy(w)
	for i in 40 * Balance.TICKS_PER_DAY:
		w.step()
		other.step()
	check(w.months >= 3 and w.trade_total > 0 and w.stock("cloth") == 20, "a real city exports stock while the calendar runs")
	check(w.ships == other.ships and w.money == other.money and w.trade_total == other.trade_total, "full simulation after saving at sea")


func _visitors() -> void:
	var w := _harbour()
	var office := w.place("tradepost", 21, 21, true, false)
	office.staff = 3
	w.trade_policy.clear()
	w.money = 110
	TradeSys.set_policy(w, "tea", TradeSys.MODE_IMPORT, 10)
	TradeSys.set_policy(w, "spice", TradeSys.MODE_IMPORT, 10)
	TradeSys.monthly(w)
	check(w.money >= 0 and w.stock("tea") == 2 and w.stock("spice") == 0, "all imports share a budget")
	w.money = 5000
	w.ships.append({"state": "back", "kind": "merchant", "cargo": {"tea": 8}})
	TradeSys.monthly(w)
	check(w.stock("tea") == 2, "do not rebuy cargo already paid for")


func _requests() -> void:
	var w := _harbour()
	for kind: String in ["goods", "coins"]:
		check(CourtSys.propose(w, kind), "court request")
		check(EventSys.describe(w).choices.size() == 2, "accept or decline")
		EventSys.choose(w, 0)
		w = _copy(w)
		var before := w.requests_met
		check(CourtSys.deliver(w) and w.requests_met == before + 1 and not CourtSys.deliver(w), "deliver once")
	CourtSys.propose(w, "coins")
	EventSys.choose(w, 0)
	var favor := w.favor
	for m in CourtSys.TERM:
		CourtSys.monthly(w)
	check(w.request.is_empty() and w.favor == favor - 10, "missed deadline")


func _fleet() -> void:
	var w := _harbour()
	check(TradeSys.build_ship(w, "war"), "commission a fleet")
	for day in 70:
		TradeSys.daily(w)
	var camp := w.place("camp", 24, 21, true, false)
	var sq := Squad.new()
	sq.home = camp.id
	sq.n = 12
	sq.n_max = 12
	sq.hp = 12 * float(sq.unit().hp)
	MilitarySys._add_squad(w, sq)
	CourtSys.propose(w, "den")
	EventSys.choose(w, 0)
	var den: String = w.request.den
	w.dens[den].str = 5.0
	check(TradeSys.launch(w, den, 12) and w.troops() == 0, "company embarked")
	check(not TradeSys.launch(w, den, 0), "one expedition at a time")
	w = _copy(w)
	while not w.fleet.is_empty() and w.fleet.state == "out":
		TradeSys.daily(w)
	check(w.decision.get("kind") == "report" and w.dens_cleared == 1, "expedition report")
	EventSys.choose(w, 0)
	var survivors := int(w.fleet.get("men", -1))
	for day in 100:
		TradeSys.daily(w)
	CourtSys.monthly(w)
	check(w.troops() == survivors and survivors > 0, "survivors return to an emptied camp")
	check(w.fleet.is_empty() and TradeSys.war_ready(w) == 1 and w.requests_met == 1, "ship returned, court informed")


func _chart(locale: String) -> void:
	var w := _harbour()
	TradeSys.build_ship(w, "merchant")
	TradeSys.assign(w, 1, "yangzhou")
	for day in 54:
		TradeSys.daily(w)
	load("res://src/ui/ui.gd").reset_theme()
	var ui: Control = load("res://src/ui/ui_root.gd").new()
	root.add_child(ui)
	var chart: Variant = load("res://src/ui/world_window.gd").new(w)
	ui.add_child(chart)
	var shots := OS.get_cmdline_user_args().has("--shots") and DisplayServer.get_name() != "headless"
	for t: String in ["port", "ships", "goods", "fleet", "court"]:
		chart.show_tab(t)
		await process_frame
		await process_frame
		check(chart._pane.get_child_count() > 0, "chart tab " + locale + " " + t)
		check(chart.frame.size.x <= ui.size.x and chart.frame.size.y <= ui.size.y, "fits viewport " + locale + " " + t)
		check(chart._pane.get_combined_minimum_size().x <= chart._scroll.size.x, "no horizontal clipping " + locale + " " + t)
		if shots:
			await RenderingServer.frame_post_draw
			DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://.shots"))
			var prefix := "" if locale == "ko" else locale + "_"
			root.get_texture().get_image().save_png("res://.shots/voyage_" + prefix + t + ".png")
	ui.queue_free()
	await process_frame
