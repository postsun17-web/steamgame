extends SceneTree
## In-memory fixtures only. Real accounts, orders, choices and port controls.

var checks := 0
var failures := 0


func _init() -> void:
	_run.call_deferred()


func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("DEPTH: ", message)


func _copy(w: World) -> World:
	return World.from_dict(bytes_to_var(var_to_bytes(w.to_dict())))


func _ship(id: int) -> Dictionary:
	return {"id":id, "state":"out", "dest":"yangzhou", "cargo":{}, "kind":"merchant", "earned":0, "trips":0, "t":0, "days":4}


func _imports(w: World) -> void:
	if not w.known_ports.has("yangzhou"):
		w.known_ports.append("yangzhou")
	w.trade_policy.clear()
	w.money = 20000
	for g in ["pottery", "silk"]:
		w.take_stock(g, w.stock(g))
		TradeSys.set_policy(w, g, TradeSys.MODE_IMPORT, 120)
	check(not TradeSys.set_route_import(w, "yangzhou", "wood"), "reject unlisted good")
	check(not TradeSys.set_route_import(w, "unknown", "silk"), "reject unknown port")
	check(TradeSys.set_route_import(w, "yangzhou", "silk"), "choose preferred import")
	check(TradeSys.import_order(w, "mingzhou") == Goods.ALL, "other routes unchanged")
	var copy := _copy(w)
	var cash := copy.money
	for id in [1,2]:
		var ship := _ship(id)
		copy.ships.append(ship)
		TradeSys._arrive(copy, ship)
	check(copy.ships[0].cargo == {"silk":100}, "saved priority fills first hold")
	check(copy.ships[1].cargo == {"silk":20,"pottery":80}, "subtract inbound, fill remaining room")
	check(cash - copy.money == 120*TradeSys.buy_price(copy, "yangzhou", "silk") + 80*TradeSys.buy_price(copy, "yangzhou", "pottery"), "exact expense")
	var tight := _copy(w)
	tight.money = TradeSys.buy_price(w, "yangzhou", "silk") + 1
	var small := _ship(3)
	TradeSys._arrive(tight, small)
	check(small.cargo == {"silk":1} and tight.money == 1, "limited budget")
	TradeSys.set_policy(copy, "silk", TradeSys.MODE_NONE, 0)
	var idle := _ship(4)
	TradeSys._arrive(copy,idle)
	check(idle.cargo == {"pottery":40}, "inactive order respects policy and inbound stock")
	check(TradeSys.set_route_import(w, "yangzhou", "") and w.route_imports.is_empty(), "restore default")
	check(TradeSys.import_order(w, "yangzhou") == Goods.ALL, "catalog order unchanged")
	var old := w.to_dict()
	old.erase("route_imports")
	check(World.from_dict(old).route_imports.is_empty(), "pre-priority save")


func _express() -> void:
	for era in SettingDB.ERAS:
		var w := Scenario.new_game(CampaignDB.start_opts(SettingDB.find("japan",era).id + "_1","Port"))
		var cash := w.money
		var standard := CivicSys._quote(w, 1, 0)
		var fast := CivicSys._quote(w, 1, 0, 1)
		check(fast.cost == 50 and fast.pay - fast.cost == standard.pay - 15 and fast.days < standard.days, "express cost and time")
		check(CivicSys.order(w, 1, 0, 1) and w.money == cash - fast.cost, "pay on signing")
		check(CivicSys.cancel(w,0) and w.money == cash and not CivicSys.cancel(w,0), "refund only once")
		w.money = fast.cost - 1
		check(not CivicSys.order(w, 1, 0, 1), "insufficient cash")
		w.money = cash
		w.give_stock("wood", 8)
		CivicSys.order(w, 1, 0, 1)
		var copy := _copy(w)
		for d in fast.days:
			CivicSys.daily(copy)
		check(copy.money == cash - fast.cost + fast.pay and copy.civic.get("done",0) == 1, "saved terms settle")


func _ready_city() -> World:
	var w := Scenario.new_game(CampaignDB.start_opts("korea_silla_2","Port"))
	check(not MissionSys.advance_event(w), "cannot advance before goals")
	w.pop = 300
	w.give_stock("pottery",40)
	w.civic.done = 2
	Scenario._place_near(w, "house", w.entry, 12)
	for b: Building in w.buildings.values():
		if b.def.is_house():
			b.tier = 3
	check(MissionSys.can_advance_event(w), "all city objectives")
	return w


func _goals(w: World) -> void:
	var copy := _copy(w)
	var state := copy.rng.state
	check(MissionSys.advance_event(copy) and copy.raid_cd == 1, "optional first event")
	check(copy.rng.state == state and copy.months == 0 and copy.raids_repelled == 0, "no time skip or goal credit")
	check(not MissionSys.advance_event(_copy(copy)), "cannot request twice after load")
	check(w.raid_cd > 1, "declining leaves original schedule")
	var base := MissionSys.bonuses(w)
	check(base[0][1] == 0 and base[1][1] == 0 and base[2][1] == 0, "no free recognition")
	copy.known_ports.pop_back()
	for port: Dictionary in TradeSys.ports(copy):
		if port.id not in TradeSys.starting_ports(copy) and TradeSys.port_open(copy, port.id):
			for i in [1,2]:
				var ship := _ship(i)
				ship.dest = port.id
				TradeSys._arrive(copy, ship)
			break
	check(MissionSys.bonuses(copy)[0][1] == 1, "repeat calls count as one new port")
	copy.ships.append(_ship(3))
	copy.earn(108, "trade")
	copy.spend(100, "trade")
	copy.history.append({"led":copy.ledger.duplicate()})
	MissionSys.monthly(copy)
	check(MissionSys.trade_run(copy) == 0 and copy.history.back().merchant_upkeep == 8, "sales minus purchases and merchant upkeep")
	for net in [3,2,0,12,-1,3,5,6,0]:
		w.history.append({"led":{"trade":net}})
	check(MissionSys.trade_run(_copy(w)) == 3, "best consecutive profitable months")
	for district: Dictionary in w.districts.values():
		district.stage = 5
		break
	check(MissionSys.bonuses(w)[2][1] == 1, "completed district only")
	w.raids_repelled = 1
	MissionSys.monthly(w)
	check(w.mission_state == "won" and MissionSys.met_count(w) == 5, "original win before all bonuses")
	w.history.clear()
	check(MissionSys.bonuses(_copy(w))[1][1] == 3, "result frozen after reload")


func _run() -> void:
	var w := _ready_city()
	var trading := Scenario.new_game(CampaignDB.start_opts("korea_silla_4","Port"))
	_imports(trading)
	_express()
	var ui: Variant = load("res://src/ui/ui_root.gd").new()
	root.add_child(ui)
	ui.scale = Vector2.ONE
	ui.size = Vector2(1280,720)
	var lang := root.get_node("Lang")
	root.get_node("Sfx").get("events").clear()
	root.get_node("Music").set_process(false)
	for locale in ["ko","en","ja","zh_CN","zh_TW"]:
		lang.set("locale", locale)
		var kit: Variant = load("res://src/ui/ui.gd")
		kit.reset_theme()
		ui.theme = kit.build_theme()
		var city := _copy(w)
		var panel: Variant = load("res://src/ui/dialog.gd").new("Port",Vector2(700,0))
		ui.add_child(panel)
		load("res://src/ui/screens.gd").mission_extras(city, panel.body)
		var action := panel.find_child("AdvanceEvent",true,false) as Button
		check(action != null, locale + " early option visible")
		if action != null:
			action.pressed.emit()
		check(city.raid_cd == 1, locale + " button applies")
		panel.queue_free()
		var window: Variant = load("res://src/ui/world_window.gd").new(trading)
		ui.add_child(window)
		window.map.selected = "yangzhou"
		window.show_tab("port")
		for frame in 4:
			await process_frame
		var pick := window.find_child("RouteImport",true,false) as OptionButton
		check(pick != null and pick.item_count == 4, locale + " route controls")
		if pick != null:
			pick.item_selected.emit(3)
			check(trading.route_imports.get("yangzhou","") == "silk", locale + " priority selection")
			TradeSys.set_route_import(trading, "yangzhou", "")
		check(window.frame.size.x <= 1280 and window.frame.size.y <= 720, locale + " fits")
		window.queue_free()
		await process_frame
	ui.queue_free()
	_goals(w)
	root.get_node("Music").stop()
	await process_frame
	print("DEPTH: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
