extends SceneTree
## Use real deliveries, no profile or player saves. The pledge is a chapter fixture.
var failed := 0
var checks := 0

func _init() -> void:
	_run.call_deferred()


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		printerr("FAIL: ", label)


func _deliver(w: World, special: int = 0) -> void:
	check(CivicSys.order(w, 0, 0, special), w.setting_id + " order accepted")
	for day in 32:
		CivicSys.daily(w)
	check(w.civic.jobs.is_empty(), w.setting_id + " order settled")


func _run() -> void:
	for id: String in SettingDB.ids():
		var w := Scenario.new_game(CampaignDB.start_opts(id + "_1", "Growth"))
		var nation := SettingDB.nation_of(id)
		var first := CivicSys._quote(w, 0, 0, 1)
		var action := 1 if nation == "korea" else 2
		var later := CivicSys._quote(w, action, 0, 1)
		var base := CivicSys._quote(w, 0, 0)
		var favor := w.favor
		w.legacy.active = "a0"
		var target := int(CivicSys.options(w)[0].id)
		check(CivicSys.order(w, 0, target) and CivicSys.cancel(w, target), id + " cancelled")
		check(LegacySys.progress(w) == 0 and not w.civic.has("done"), id + " cancellation gives no credit")
		_deliver(w)
		var unlocked := CivicSys._quote(w, 0, 0, 1)
		check(CivicSys._quote(w, 0, 0).days == base.days - 1, id + " pledge saves a day")
		check(w.favor == favor, id + " no early favour")
		check(CivicSys._quote(w, action, 0, 1).days == later.days - (2 if nation == "korea" else 0), id + " other pledge excluded")
		match nation:
			"korea": check(unlocked.days == first.days - 3, id + " faster fleet and pledge")
			"china": check(unlocked.rice == first.rice + 10, id + " grain bonus")
			"japan": check(unlocked.cost == first.cost - 10, id + " express discount")
		w = World.from_dict(bytes_to_var(var_to_bytes(w.to_dict())))
		_deliver(w)
		_deliver(w)
		check(LegacySys.progress(w) == 3 and w.favor == favor, id + " repeat credit once at review")
		var master := CivicSys._quote(w, action, 0, 1)
		if nation == "japan":
			var before := int(w.civic.trust0)
			_deliver(w, 1)
			check(w.civic.trust0 == before + 10, id + " street trust")
		else:
			check(master.pay == later.pay + 30, id + " premium")
		check(w.chronicle.filter(func(e): return e.key == "growth.unlocked").size() == 2, id + " two unlocks")
		check(w.chronicle.filter(func(e): return e.key == "growth.pledged").size() == 1, id + " one pledge")
		w.months = 12
		LegacySys.monthly(w)
		LegacySys.monthly(w)
		check(w.favor == favor + 3 and LegacySys.progress(w) == 0, id + " annual review exactly once")
		check(CivicSys._quote(w, 0, 0).days == base.days, id + " boost expires")
		w.months = 24
		LegacySys.monthly(w)
		check(w.favor == favor, id + " unfulfilled next year")
	await _windows()
	print("GROWTH: ", checks, " checks, ", failed, " failures")
	quit(1 if failed else 0)


func _windows() -> void:
	root.get_node("Sfx").get("events").clear()
	var lang := root.get_node("Lang")
	var book := load("res://src/ui/civic_window.gd")
	var theme_factory := load("res://src/ui/ui.gd")
	for nation: String in SettingDB.NATIONS:
		var id: String = SettingDB.find(nation, 1).id
		var city := Scenario.new_game(CampaignDB.start_opts(id + "_1", "Ledger"))
		city.legacy.active = "a0"
		lang.set_scope(id, nation)
		root.get_node("Assets").use_style(id)
		for locale in ["ko","en","ja","zh_CN","zh_TW"]:
			lang.locale = locale
			theme_factory.reset_theme()
			var theme: Theme = theme_factory.build_theme()
			var w := World.from_dict(city.to_dict())
			var panel: Variant = book.new(w)
			panel.theme = theme
			root.add_child(panel)
			var before: String = panel.pledge.text
			check(before.contains("0/1"), id + " pending " + locale)
			_deliver(w)
			check(CivicSys.order(w, 0, 0, 1), id + " sign fast order")
			panel.refresh()
			for frame in 5:
				await process_frame
			check(panel.pledge.text.replace("＋", "+").contains("+3") and panel.pledge.text != before, id + " fulfilled " + locale)
			check(panel.frame.size.x <= 1280 and panel.frame.size.y <= 720, id + " fit " + locale + str(panel.frame.size))
			for line: Label in [panel.pledge, panel.growth, panel.benefits[0], panel.benefits[1], panel.details[0]]:
				check(not line.text.contains("growth.") and not line.text.contains("{"), id + " visible copy " + locale)
			panel.queue_free()
			await process_frame
