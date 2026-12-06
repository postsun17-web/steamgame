extends SceneTree
## In-memory campaign fixtures. Use real order booking and settlement.
var checks := 0
var failures := 0


func _init() -> void:
	_run.call_deferred()


func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("PATH: ", message)


func _copy(w: World) -> World:
	return World.from_dict(bytes_to_var(var_to_bytes(w.to_dict())))


func _city(id: String) -> World:
	return Scenario.new_game(CampaignDB.start_opts(id, "Port"))


func _contract(id: String) -> World:
	var w := _city(id)
	var nation := SettingDB.nation_of(w.setting_id)
	var action := 2 if nation == "china" else 1
	check(MissionSys.choose_civic(w, true), id + " choose path")
	check(not MissionSys.choose_civic(w, true), id + " no repeated switch")
	var g: Array = MissionSys.goals(w).back()
	check(g[0] == "civic_path" and CampaignDB.get_mission(id).goals.back()[0] == "civic", id + " local goal")
	var q := CivicSys._quote(w, action, 0)
	w.give_stock(q.good, q.qty)
	check(CivicSys.order(w, action), id + " book")
	w = _copy(w)
	check(MissionSys.civic_option(w).active and not MissionSys.met(w,g), id + " pending contract after load")
	for day in q.days:
		CivicSys.daily(w)
	check(w.civic.get("done", 0) == 1, id + " one completed contract")
	match nation:
		"korea":
			check(not MissionSys.met(w,g), "initial ports excluded")
			for port: Dictionary in TradeSys.ports(w):
				if port.id not in TradeSys.starting_ports(w) and TradeSys.port_open(w, port.id):
					w.known_ports.append(port.id)
					break
		"china":
			w.take_stock("rice", w.stock("rice"))
			w.give_stock("rice", 40)
			var depot: Building = w.depots.front()
			depot.ledger["lots"] = {"rice":{999:1}}
			check(not MissionSys.met(w,g), "private lot excluded from public reserve")
			depot.ledger.erase("lots")
		"japan":
			var shop := Scenario._place_near(w, "shop", w.entry, 24)
			check(shop != null, "shop site")
			if shop != null:
				shop.has_road = true
				shop.staff = 1
				shop.paused = true
				check(not MissionSys.met(w,g), "closed shop excluded")
				shop.paused = false
	check(MissionSys.met(w,g) and MissionSys.civic_option(w).ready, id + " alternative complete")
	check(MissionSys.choose_civic(w,false) and not MissionSys.met(w,MissionSys.goals(w).back()), id + " reversible")
	check(MissionSys.choose_civic(w,true) and w.civic.done == 1, id + " no manufactured credit")
	var standard := _copy(w)
	standard.civic.done = 3
	check(MissionSys.goals(standard).back()[0] == "civic" and MissionSys.civic_option(standard).is_empty(), id + " original count accepted")
	return w


func _calendar() -> void:
	var w := _city("korea_silla_5")
	check(not MissionSys.advance_event(w), "city goals outstanding")
	w.pop = 350
	w.trade_total = 15000
	w.requests_met = 1
	w.festivals = 2
	w.civic.done = 5
	var state := w.rng.state
	check(MissionSys.advance_event(w) and w.raid_cd == 1 and w.rng.state == state, "calendar change only")
	w = _copy(w)
	w.raid_cd = 10
	check(not MissionSys.advance_event(w), "no repeat after reload")
	w.raid_count = 1
	w.raids_repelled = 1
	w.raid = {"pending":true}
	check(not MissionSys.advance_event(w), "ongoing event untouched")
	w.raid.clear()
	check(MissionSys.advance_event(w) and w.raids_repelled == 1 and w.months == 0, "next event only")
	w.raids_repelled = 2
	w.raid_count = 2
	w.raid_cd = 10
	check(not MissionSys.advance_event(w), "no more when target reached")
	MissionSys.monthly(w)
	check(w.mission_state == "won" and not MissionSys.advance_event(w), "unchanged city win")


func _alternative_result(w: World) -> void:
	w.pop = 350
	w.trade_total = 6000
	Scenario._place_near(w, "temple", w.entry, 20)
	for i in 8:
		Scenario._place_near(w, "house", w.entry, 20)
	for b: Building in w.buildings.values():
		if b.def.is_house():
			b.tier = 3
	MissionSys.monthly(w)
	check(w.mission_state == "won" and w.civic.done == 1, "alternative closes mission with actual order count")
	if w.mission_state != "won":
		return
	var copy := _copy(w)
	copy.civic.done = 10
	check(MissionSys.goals(copy).back()[0] == "civic_path" and copy.legacy.result.values.back() == 2,
		"result retains selected goal after further play")
	check(not MissionSys.choose_civic(copy, false), "closed mission route locked")


func _run() -> void:
	_calendar()
	check(MissionSys.civic_option(_city("korea_silla_1")).is_empty(), "first mission unchanged")
	_alternative_result(_contract("korea_silla_3"))
	_contract("japan_edo_3")
	var city := _contract("china_qing_3")
	var ui: Variant = load("res://src/ui/ui_root.gd").new()
	root.add_child(ui)
	ui.size = Vector2(1280,720)
	var lang := root.get_node("Lang")
	root.get_node("Sfx").get("events").clear()
	root.get_node("Music").set_process(false)
	for locale in ["ko","en","ja","zh_CN","zh_TW"]:
		lang.set("locale",locale)
		var kit: Variant = load("res://src/ui/ui.gd")
		kit.reset_theme()
		ui.theme = kit.build_theme()
		var panel: Variant = load("res://src/ui/dialog.gd").new("Port", Vector2(700,0))
		ui.add_child(panel)
		var copy := _copy(city)
		load("res://src/ui/screens.gd").mission_extras(copy, panel.body)
		for frame in 3:
			await process_frame
		var toggle := panel.find_child("CivicPath",true,false) as Button
		check(toggle != null and panel.frame.size.x <= 710, locale + " mission option fits")
		if toggle:
			toggle.pressed.emit()
			check(not MissionSys.civic_option(copy).active, locale + " button returns to orders")
		panel.queue_free()
		await process_frame
	ui.queue_free()
	root.get_node("Music").stop()
	await process_frame
	print("PATH: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
